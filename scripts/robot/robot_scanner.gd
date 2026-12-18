class_name RobotScanner
extends Node3D
## The robot's scanner (child of Robot). SCAN sends a pulse of light (scan_pulse.gdshader) across
## the floor in front; it samples the FloorPatch masks in that cone, picks the most important
## dirt (oil/stain > tall grass > dust) and emits `scanned` with DirtKinds.result(). The pulse is
## green when the robot owns everything needed, coral when something is missing.

## Emitted when the pulse REACHES the dirt (not on the button press).
signal scanned(result: Dictionary)
## Emitted when the scanned dirt leaves the scanner cone (the HUD hides its bubble).
signal lost

const SHADER := preload("res://assets/shaders/scan_pulse.gdshader")
const GLOW_SHADER := preload("res://assets/shaders/scan_wall_glow.gdshader")
const CLIP_N := 33            ## rays across the cone (keep in sync with scan_pulse.gdshader)
const RAY_HEIGHT := 0.06      ## above the floor: rugs pass under it, walls and props stop it
const RAY_MASK := 1 | 4       ## world + physics props
const GLOW_HEIGHT := 0.32     ## m, of the band on a wall
const GLOW_LINK := 0.2        ## m: hits closer than this are one surface
## Test (human's idea): always laser green like the visor; the bubble already says what is missing.
const LASER_ALWAYS := true
const OK_COLOR := Color(0.45, 1.0, 0.2)
const MISSING_COLOR := Color(1.0, 0.42, 0.4)

@export var reach := 1.2
## Half the visor's arc (Robot: TAU / 5 * 0.85): the light leaves the visor, so the slice matches it.
@export var half_angle := TAU / 10.0 * 0.85
## The light starts a little past the robot's rim (it can't reach under the body from the visor).
@export var inner_radius := 0.24
@export var duration := 0.8
@export var cooldown := 0.5
## First time a dirt kind is read: hold the scanner on it this long (radial ring) to learn it; then it
## is known and every later scan shows its card at once (human).
@export var analyze_time := 1.2

## Dirt kinds already analysed (kind -> true).
var known := {}

var robot: Robot
var last_result: Dictionary = {}

var _pulse: MeshInstance3D
var _glow: MeshInstance3D
var _glow_mesh: ImmediateMesh
var _glow_mat: ShaderMaterial
var _mat: ShaderMaterial
var _t := -1.0
var _cool := 0.0
var _pending: Dictionary = {}
var _pending_at := 0.0
var _shown := false
var _holding := false
var _hold := 0.0
var _rescan_in := 0.0
var _an: Dictionary = {}  # result being analysed (unknown kind)
var _an_t := 0.0
var _ring: ScanProgress
var _ring_flash := -1.0


func _ready() -> void:
	robot = get_parent() as Robot
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"reach", reach)
	_mat.set_shader_parameter(&"half_angle", half_angle)
	_mat.set_shader_parameter(&"inner", inner_radius)
	_pulse = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(reach * 2.0, reach * 2.0)
	_pulse.mesh = pm
	_pulse.material_override = _mat
	_pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pulse.top_level = true
	_pulse.visible = false
	add_child(_pulse)
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_glow_mesh = ImmediateMesh.new()
	_glow = MeshInstance3D.new()
	_glow.mesh = _glow_mesh
	_glow.material_override = _glow_mat
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.top_level = true
	_glow.extra_cull_margin = 16.0
	_glow.visible = false
	add_child(_glow)
	add_child(SonarFx.new())
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_ring = ScanProgress.new()
	_ring.visible = false
	layer.add_child(_ring)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameInput.SCAN):
		scan()


func _process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	_check_lost()
	_analyze(delta)
	if _t < 0.0:
		return
	# held: the cone stays open, follows the robot and re-reads the floor a few times a second;
	# released: it eases out (hold 1 -> 0) and the normal fade finishes it
	var held := _holding and InputMap.has_action(GameInput.SCAN) and Input.is_action_pressed(GameInput.SCAN)
	_holding = held
	_hold = move_toward(_hold, 1.0 if held and _t >= 0.55 else 0.0, delta * (6.0 if held else 3.0))
	var eased := _hold * _hold * (3.0 - 2.0 * _hold)
	_mat.set_shader_parameter(&"hold", eased)
	_glow_mat.set_shader_parameter(&"hold", eased)
	# the cone always rides with the robot (also while the first sweep animates)
	_pulse.global_transform = Transform3D(Basis(Vector3.UP, robot.rotation.y), robot.global_position + Vector3(0, 0.012, 0))
	_update_clip()
	if _hold > 0.0:
		_rescan_in -= delta
		if _rescan_in <= 0.0 and _pending.is_empty():
			_rescan_in = 0.25
			_rescan()
	_t = minf(_t + delta / duration, 1.0) if _hold > 0.0 else _t + delta / duration
	_mat.set_shader_parameter(&"progress", minf(_t, 1.0))
	_glow_mat.set_shader_parameter(&"progress", minf(_t, 1.0))
	if not _pending.is_empty() and _t >= _pending_at:
		if _pending.get("kind", &"") != &"":  # nothing worth a card in the cone: no bubble at all
			_found(_pending)
		_pending = {}
	if _t >= 1.0 and _hold <= 0.0:
		_t = -1.0
		_pulse.visible = false
		_glow.visible = false


## True while a pulse is sweeping (the robot lights its visor green).
func is_active() -> bool:
	return _t >= 0.0


## Fire a pulse and return the result (also emitted). Does nothing during the cooldown.
func scan() -> Dictionary:
	if _cool > 0.0 or robot == null:
		return {}
	_cool = cooldown
	last_result = read_cone()
	_mat.set_shader_parameter(&"color", OK_COLOR if LASER_ALWAYS or last_result["all_owned"] else MISSING_COLOR)
	# the pulse lies on the floor, aligned with the robot (its -Z = forward)
	_pulse.global_transform = Transform3D(Basis(Vector3.UP, robot.rotation.y), robot.global_position + Vector3(0, 0.012, 0))
	_update_clip()
	_pulse.visible = true
	_glow.visible = true
	_t = 0.0
	_mat.set_shader_parameter(&"progress", 0.0)
	_glow_mat.set_shader_parameter(&"progress", 0.0)
	_holding = true  # pressed now: holding keeps it open
	_hold = 0.0
	# the bubble appears when the sweeping front reaches the dirt
	_pending = last_result
	var d := Vector2(last_result["point"].x - robot.global_position.x, last_result["point"].z - robot.global_position.z).length()
	_pending_at = clampf(d / reach, 0.15, 0.9)
	return last_result


## Centre of the blob of `kind` that contains (or is nearest to) `guess`: flood-fill a 4 cm grid
## (up to ~0.7 m around) from the guess over dirty cells and take the centroid of what it reaches,
## so neighbouring blobs and the scanner cone don't bias it.
func _centre(guess: Vector3, kind: StringName) -> Vector3:
	const N := 35
	const STEP := 0.04
	var half := N / 2
	var dirty := PackedByteArray()
	dirty.resize(N * N)
	for ix in N:
		for iz in N:
			var q := guess + Vector3(ix - half, 0, iz - half) * STEP
			var patch := _patch_at(q)
			if patch == null:
				continue
			var s := patch.sample(q)
			var v := patch.paint_at(q) if kind == &"tinta" else (s.x if kind == &"poeira" else (patch.grass_height(q) if kind == &"grama" else s.y))
			dirty[ix * N + iz] = 1 if v > 0.3 else 0
	# start from the dirty cell nearest the guess
	var start := -1
	var best_d := INF
	for i in N * N:
		if dirty[i] == 1:
			var dd := Vector2(i / N - half, i % N - half).length_squared()
			if dd < best_d:
				best_d = dd
				start = i
	if start < 0:
		return guess
	var seen := PackedByteArray()
	seen.resize(N * N)
	var stack := [start]
	seen[start] = 1
	var sum := Vector2.ZERO
	var count := 0
	while not stack.is_empty():
		var i: int = stack.pop_back()
		var cx := i / N
		var cz := i % N
		sum += Vector2(cx, cz)
		count += 1
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + o.x
			var nz: int = cz + o.y
			if nx < 0 or nz < 0 or nx >= N or nz >= N:
				continue
			var j := nx * N + nz
			if dirty[j] == 1 and seen[j] == 0:
				seen[j] = 1
				stack.append(j)
	var c := sum / count - Vector2(half, half)
	return guess + Vector3(c.x, 0, c.y) * STEP


## Dirt amount of `kind` at a floor point (0 off patches).
func _dirt_at(q: Vector3, kind: StringName) -> float:
	if kind == &"grudado":
		return 1.0 if _stuck_near(q, 0.14) != null else 0.0
	if kind in [&"tapete", &"espuma", &"tapete_molhado"]:
		var rug := Rug.at(get_tree(), q)
		if rug == null or rug.done:
			return 0.0
		var m := rug.sample(q)
		return m.b if kind == &"espuma" else (m.a if kind == &"tapete_molhado" else m.r + m.g + m.b + m.a)
	var patch := _patch_at(q)
	if patch == null:
		return 0.0
	var s := patch.sample(q)
	if kind == &"polir":
		return 1.0 if patch.wants_wax() and FloorPatch.texel_needs_polish(patch.wax_at(q), patch.polish_at(q)) else 0.0
	if kind == &"tinta":
		return patch.paint_at(q)
	return s.x if kind == &"poeira" else (patch.grass_height(q) if kind == &"grama" else s.y)


## Walk from the robot toward `c` and return a point ~12 cm inside the first dirty sample.
func _near_edge(c: Vector3, kind: StringName) -> Vector3:
	var from := Vector3(robot.global_position.x, c.y, robot.global_position.z)
	var d := from.distance_to(c)
	for i in range(0, 40):
		var q := from.lerp(c, minf(0.025 * i / maxf(d, 0.01), 1.0))
		var patch := _patch_at(q)
		if patch == null:
			continue
		var s := patch.sample(q)
		var v := patch.paint_at(q) if kind == &"tinta" else (s.x if kind == &"poeira" else (patch.grass_height(q) if kind == &"grama" else s.y))
		if v > 0.3:
			return q.move_toward(c, 0.12)
	return c


## Rough radius (m) of the blob of `kind` around its centre: furthest dirty sample on 8 rays.
func _extent(c: Vector3, kind: StringName) -> float:
	var far := 0.05
	for k in 8:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8.0)
		for i in range(1, 16):
			var q := c + dir * (0.04 * i)
			var patch := _patch_at(q)
			if patch == null:
				break
			var s := patch.sample(q)
			var v := patch.paint_at(q) if kind == &"tinta" else (s.x if kind == &"poeira" else (patch.grass_height(q) if kind == &"grama" else s.y))
			if v < 0.25:
				break
			far = maxf(far, 0.04 * i)
	return far


## Hide the bubble when the scanned dirt is no longer in front of the robot.
func _check_lost() -> void:
	if not _shown or last_result.is_empty():
		return
	var to: Vector3 = last_result["point"] - robot.global_position
	to.y = 0.0
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, robot.rotation.y)
	var ang := absf(fwd.signed_angle_to(to, Vector3.UP)) if to.length() > 0.05 else 0.0
	if to.length() > reach * 1.3 or ang > half_angle * 1.4:
		_shown = false
		lost.emit()


## Sample the floor in the cone ahead and build the scan result (no VFX). Adds "point" (Vector3, world).
func read_cone() -> Dictionary:
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, robot.rotation.y)
	var best_kind := &""
	var best_score := 0.0
	var best_surface := ""
	var best_point := robot.global_position + fwd * reach * 0.5
	var best_hit := best_point
	var acc := {}  # kind -> [weighted position sum, weight]: the bubble points at the dirt's centre
	var surface := ""
	# dirt behind a wall or a prop is not read: ray per column, the cone stops there
	var limits := {}
	var skip: Array[RID] = [robot.get_rid()]
	var space := get_world_3d().direct_space_state
	for ai in range(-3, 4):
		var d := fwd.rotated(Vector3.UP, half_angle * 0.85 * ai / 3.0)
		var o := robot.global_position + Vector3(0, RAY_HEIGHT, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * reach, RAY_MASK, skip))
		if not hit.is_empty():
			limits[ai] = o.distance_to(hit["position"])
	for ri in range(1, 7):
		var dist := lerpf(inner_radius, reach, (ri - 1) / 5.0)
		for ai in range(-3, 4):
			var dir := fwd.rotated(Vector3.UP, half_angle * 0.85 * ai / 3.0)
			var p := robot.global_position + dir * dist
			if dist > limits.get(ai, INF):
				continue
			var patch := _patch_at(p)
			if patch == null:
				continue
			if surface == "":
				surface = patch.display_name
			var s := patch.sample(p)
			var g := patch.grass_height(p)
			# priority: stains (need tools) > tall grass > dust
			# no tooltip for plain dust (human): the vacuum is always on, only stains, oil and grass get a card
			var cand := [[patch.stain_kind, s.y * 3.0], [&"grama", (g - 0.3) * 2.0 if patch.grass else 0.0], [&"tinta", patch.paint_at(p) * 3.0]]
			# rugs (Rug) cover the floor under them; clean wax waiting for the polish (SQUARE)
			var rg := Rug.at(get_tree(), p)
			if rg:
				# the card names the rug cycle's next step: foam on it -> rinse with Água; clean but soaked -> dry
				var st := rg.stats()
				var stage := &"tapete"
				if st.foam > 0.004:
					stage = &"espuma"
				elif st.dirt <= Rug.DONE_DIRT and st.soap <= 0.01 and st.soak > Rug.DONE_SOAK:
					stage = &"tapete_molhado"
				cand = [[stage, 0.0 if rg.done else 0.9]]
			elif patch.wants_wax() and FloorPatch.texel_needs_polish(patch.wax_at(p), patch.polish_at(p)):
				cand.append([&"polir", 0.9])
			for c: Array in cand:
				if c[1] > 0.3:
					var e: Array = acc.get(c[0], [Vector3.ZERO, 0.0])
					acc[c[0]] = [e[0] + p * c[1], e[1] + c[1]]
				if c[1] > 0.3 and c[1] > best_score:
					best_score = c[1]
					best_kind = c[0]
					best_surface = patch.display_name
					best_point = p
					best_hit = p
	var stuck := _stuck_in_cone(fwd)
	if not stuck.is_empty():
		best_kind = &"grudado"
		best_score = 99.0
		best_point = stuck[0]
		best_hit = stuck[0]
		acc[&"grudado"] = [stuck[0], 1.0]
	var radius := 0.15
	if acc.has(best_kind):
		# the bubble sits on the dirt the cone actually sees (weighted middle of the hits), never on a
		# far-away blob centre (human: cards for dirt far from the scanner); a tyre mark or smear
		# crossing the patch would drag a centre-of-blob point way off
		best_point = acc[best_kind][0] / acc[best_kind][1]
		if _dirt_at(best_point, best_kind) < 0.3:
			best_point = best_hit
		radius = float(stuck[1]) if best_kind == &"grudado" else minf(_extent(best_point, best_kind), 0.3)
	var res := DirtKinds.result(best_kind, best_surface if best_surface != "" else surface, robot.items)
	res["point"] = best_point  # world position of the dirt (the HUD bubble points at it)
	res["radius"] = radius * 0.45  # (scaled down: the human wants the bubble just above the stain's middle) rough blob radius (m): the HUD keeps the bubble above it, not over it
	return res


func _patch_at(p: Vector3) -> FloorPatch:
	for patch: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if patch.contains(p):
			return patch
	return null


## While held: read the cone again; pop the bubble for a new dirt, hide it when the cone is clean.
func _rescan() -> void:
	var r := read_cone()
	if r.get("kind", &"") == &"":
		if _shown:
			_shown = false
			lost.emit()
		last_result = r
		return
	var moved: bool = last_result.is_empty() or r["kind"] != last_result.get("kind") \
			or (r["point"] as Vector3).distance_to(last_result["point"]) > 0.3
	last_result = r
	if moved or not _shown:
		_found(r)


## A dirt worth a card is in the cone: known kind -> card now; new kind -> start analysing it.
func _found(r: Dictionary) -> void:
	if known.has(r["kind"]):
		_shown = true
		scanned.emit(r)
		return
	if _an.is_empty() or _an["kind"] != r["kind"]:
		_an = r
		_an_t = 0.0


## The radial ring over a new dirt: fills while SCAN is held with that dirt still in the cone;
## letting go or looking away cancels it. Full -> the kind is learned and its card pops.
func _analyze(delta: float) -> void:
	var held := InputMap.has_action(GameInput.SCAN) and Input.is_action_pressed(GameInput.SCAN)
	if not _an.is_empty():
		var same: bool = not last_result.is_empty() and last_result.get("kind") == _an["kind"]
		if not held or not same or _t < 0.0:
			_an = {}
		else:
			_an_t += delta / analyze_time
			_an["point"] = last_result["point"]  # the ring follows the dirt the cone sees
			if _an_t >= 1.0:
				known[_an["kind"]] = true
				_shown = true
				scanned.emit(last_result)
				_an = {}
				_ring_flash = 0.0
	# ring look: eased fill, pop in with overshoot, flash and shrink away when done
	var cam := get_viewport().get_camera_3d()
	if not _an.is_empty() and cam:
		var k := clampf(_an_t, 0.0, 1.0)
		var pin := clampf(_an_t * 7.0, 0.0, 1.0)  # pop in with an overshoot
		_ring.visible = true
		_ring.position = cam.unproject_position((_an["point"] as Vector3) + Vector3(0, 0.12, 0))
		_ring.pop = pin + sin(pin * PI) * 0.3
		_ring.alpha = 1.0
		_ring.progress = k * k * (3.0 - 2.0 * k)
		_ring.queue_redraw()
	elif _ring_flash >= 0.0:
		# pum: a quick swell and vanish as the card appears
		_ring_flash += delta / 0.22
		var f := clampf(_ring_flash, 0.0, 1.0)
		_ring.progress = 1.0
		_ring.pop = 1.0 + f * 0.6
		_ring.alpha = 1.0 - f * f
		_ring.queue_redraw()
		if _ring_flash >= 1.0:
			_ring_flash = -1.0
			_ring.visible = false
	else:
		_ring.visible = false


## Rays across the cone at ankle height: where one hits a wall or a prop, the light stops (clip
## distances for the pulse shader) and spills onto that surface (the glow strip).
func _update_clip() -> void:
	var space := get_world_3d().direct_space_state
	var basis := Basis(Vector3.UP, robot.rotation.y)
	var origin := robot.global_position + Vector3(0, RAY_HEIGHT, 0)
	var clip := PackedFloat32Array()
	clip.resize(CLIP_N)
	var hits: Array = []  # per ray: [point, horizontal normal, distance] or null
	var skip: Array[RID] = [robot.get_rid()]
	for i in CLIP_N:
		var ang := lerpf(-half_angle, half_angle, i / float(CLIP_N - 1))
		var dir := basis * Vector3(sin(ang), 0.0, -cos(ang))
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * (reach + 0.05), RAY_MASK, skip)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			clip[i] = reach + 1.0
			hits.append(null)
		else:
			var dist := origin.distance_to(hit["position"])
			clip[i] = dist
			var n: Vector3 = hit["normal"]
			n.y = 0.0
			hits.append([hit["position"], n.normalized() if n.length() > 0.01 else -dir, dist])
	_mat.set_shader_parameter(&"clip_r", clip)
	_build_glow(hits, robot.global_position.y)


## A vertical strip along each connected run of hits, lifted 1 cm off the surface.
func _build_glow(hits: Array, floor_y: float) -> void:
	_glow_mesh.clear_surfaces()
	_glow_mat.set_shader_parameter(&"color", _mat.get_shader_parameter(&"color"))
	var begun := false
	for i in CLIP_N - 1:
		var a: Variant = hits[i]
		var b: Variant = hits[i + 1]
		if a == null or b == null or (a[0] as Vector3).distance_to(b[0]) > GLOW_LINK:
			continue
		if not begun:
			_glow_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			begun = true
		var ends: Array = []
		for k in 2:
			var h: Array = a if k == 0 else b
			var along := (i + k) / float(CLIP_N - 1)
			var edge := smoothstep(0.0, 0.16, 1.0 - absf(along * 2.0 - 1.0))  # fades at the cone's sides
			var near := 1.0 - clampf((h[2] as float) / reach, 0.0, 1.0)
			var base: Vector3 = (h[0] as Vector3) + (h[1] as Vector3) * 0.01
			base.y = floor_y
			ends.append([base, Color(edge * (0.25 + 0.75 * near), clampf((h[2] as float) / reach, 0.0, 1.0), 0.0)])
		for tri: Array in [[0, 0, 1, 0, 0, 1], [1, 0, 1, 1, 0, 1]]:
			for v in 3:
				var end: Array = ends[tri[v * 2]]
				var up: int = tri[v * 2 + 1]
				_glow_mesh.surface_set_color(end[1])
				_glow_mesh.surface_set_uv(Vector2(0.0, float(up)))
				_glow_mesh.surface_add_vertex((end[0] as Vector3) + Vector3(0, GLOW_HEIGHT * up, 0))
	if begun:
		_glow_mesh.surface_end()


## The nearest StuckSpot (gum, sticker, tape) within `r` metres of a floor point, or null.
func _stuck_near(q: Vector3, r: float) -> StuckSpot:
	var best: StuckSpot = null
	var best_d := r
	for s: StuckSpot in get_tree().get_nodes_in_group(StuckSpot.GROUP):
		var d := Vector2(s.global_position.x - q.x, s.global_position.z - q.z).length() - s.radius
		if d < best_d:
			best_d = d
			best = s
	return best


## Stuck things in the cone and in the open (a ray at ankle height is not blocked before them):
## [position, radius] of the best one (the nearest to the robot's heading), or [].
func _stuck_in_cone(fwd: Vector3) -> Array:
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = [robot.get_rid()]
	var o := robot.global_position + Vector3(0, RAY_HEIGHT, 0)
	var best := []
	var best_k := INF
	for s: StuckSpot in get_tree().get_nodes_in_group(StuckSpot.GROUP):
		var v := s.global_position - robot.global_position
		v.y = 0.0
		var dist := v.length()
		if dist < inner_radius * 0.6 or dist > reach + s.radius:
			continue
		var off := absf(fwd.signed_angle_to(v, Vector3.UP))
		if off > half_angle * 0.85 + atan2(s.radius, maxf(dist, 0.05)):
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, s.global_position + Vector3(0, RAY_HEIGHT, 0), RAY_MASK, skip))
		if not hit.is_empty() and o.distance_to(hit["position"]) < dist - 0.05:
			continue  # behind a wall or a prop
		if off < best_k:
			best_k = off
			best = [s.global_position, s.radius]
	return best
