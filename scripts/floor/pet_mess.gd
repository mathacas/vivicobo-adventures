class_name PetMess
extends Node3D
## What a pet leaves in a house (night plan item 2; design in planos/casas_procedurais.md): loose
## hair, hair tufts and muddy paw prints. Standalone (FloorPatch untouched): it reads the robot each
## physics frame, like GardenLeaves.
##   PetMess.attach(level, spec)            spec keys (all optional):
##     "rects":  Array[Rect2] world XZ where hair falls (default: the patch named "room")
##     "room":   String FloorPatch.display_name to use when "rects" is empty
##     "hot":    Vector3 the pet's favourite spot (bed, sofa): hair gets denser around it
##     "paths":  Array[PackedVector3Array] the pet's walks; paw prints are stamped along them
##     "pet":    &"gato" or &"cachorro" (print size and stride)
##     "coat":   Color (sRGB) the hair colour
##     "seed":   int
##   PetMess.attach_room(level, room, pet)   one room, a hotspot and a wandering muddy walk (tests, prints).
## Three kinds, three verbs (each a gate the scanner can name):
## - Pelo solto (strands): the plain vacuum eats them on contact: a lift, a spiral into the mouth.
## - Bolinha de pelo (tufts): light fluff that the robot's bow wave pushes ahead (it rolls away);
##   Aspirar (Robot.suctioning) draws it in from a short front cone, or it is eaten when pinned
##   against a wall. Squash and stretch as it rolls, anticipation before the gulp.
## - Patinha de lama (paw prints): dried mud; the vacuum does nothing, the mop with a liquid
##   (Água / Sabão) wipes it out over a short pass (it fades, then the last bit pops off).
## Progress: total() / remaining() / fraction(); signal `cleared` when everything is gone.

signal cleared
signal item_gone(kind: StringName)

const GROUP := &"pet_mess"
const COATS := {
	&"gato": [Color(0.93, 0.62, 0.3), Color(0.55, 0.55, 0.58), Color(0.97, 0.93, 0.85), Color(0.2, 0.18, 0.17)],
	&"cachorro": [Color(0.78, 0.6, 0.38), Color(0.95, 0.88, 0.7), Color(0.35, 0.25, 0.18), Color(0.9, 0.9, 0.88)],
}
const MUD := Color(0.62, 0.5, 0.36)  ## dried mud is pale: it must read on dark wood too
const STRIDE := 20                  ## MultiMesh TRANSFORM_3D (12) + color (4) + custom (4)
const STRANDS_PER_M2 := 14.0        ## wisps (each wisp = 3 hairs in the shader)
const HOT_EXTRA := 26.0             ## extra wisps per m² right at the hotspot, falling off over HOT_R
const HOT_R := 1.1
const WALL_BIAS := 0.35             ## share of wisps nudged toward the nearest wall of their rect (hair drifts to baseboards)
const TUFTS_PER_M2 := 0.9
const WISP_LEN := Vector2(0.075, 0.115)  ## human: longer hairs
const TUFT_R := Vector2(0.03, 0.045)  ## a tangle needs more size than a ball to read
const EAT_R := 0.92                 ## x Robot.RADIUS: strands under this are eaten
const SUCK_T := 0.32                ## s: a strand's flight into the mouth
const BOW := 0.09                   ## m ahead of the bumper where the bow wave pushes tufts
const BOW_PUSH := 2.4               ## m/s² per (m/s of robot speed)
const TUFT_FRICTION := 4.5
const SUCK_CONE := 0.6              ## cos: Aspirar's front cone for tufts
const SUCK_REACH := 0.55            ## m from the robot centre
const SUCK_PULL := 5.0              ## m/s² at the rim of the cone
const PRINT_SIZE := {&"gato": 0.045, &"cachorro": 0.07}
const PRINT_STEP := {&"gato": 0.11, &"cachorro": 0.17}  ## m between prints along the walk
const PRINT_GAP := {&"gato": 0.035, &"cachorro": 0.055}  ## m left/right of the walk line
const MOP_RATE := 2.6               ## hp per second under the mop (a pass at walking speed wipes a print)
const LIQUIDS := [&"agua", &"desengordurante"]

var pet := &"gato"
var coat := Color(0.93, 0.62, 0.3)
var coats: Array[Color] = []  ## one per pet; strands and tufts pick one each (several pets = mixed colours)

var _spec := {}
var _rng := RandomNumberGenerator.new()
var _robot: Robot
var _total := 0
var _left := 0
var _done := false
# strands
var _s_mm: MultiMeshInstance3D
var _s_pos := PackedVector3Array()
var _s_yaw := PackedFloat32Array()
var _s_len := PackedFloat32Array()
var _s_t := PackedFloat32Array()     ## -1 = on the floor, else seconds into the suck animation (>= SUCK_T: gone)
var _s_buf := PackedFloat32Array()
var _s_home_pos := PackedVector3Array()  ## where each wisp started (HUD rooms count by start)
# tufts
var _t_mm: MultiMeshInstance3D
var _t_pos := PackedVector3Array()
var _t_vel := PackedVector3Array()
var _t_r := PackedFloat32Array()
var _t_roll := PackedFloat32Array()  ## accumulated roll (rad) for the squash wobble
var _t_t := PackedFloat32Array()     ## -1 = alive, else seconds into the gulp
var _t_buf := PackedFloat32Array()
var _t_home := PackedVector3Array()  ## where each tuft started
# paw prints
var _p_mm: MultiMeshInstance3D
var _p_pos := PackedVector3Array()
var _p_yaw := PackedFloat32Array()
var _p_hp := PackedFloat32Array()    ## 1 = fresh mud, 0 = gone
var _p_pop := PackedFloat32Array()   ## -1 idle, else seconds into the last-bit pop
var _p_buf := PackedFloat32Array()
var _bounds := Rect2()


static func attach(level: Node, spec: Dictionary) -> PetMess:
	var m := PetMess.new()
	m.name = "PetMess"
	m._spec = spec
	m.pet = spec.get("pet", &"gato")
	# how many pets shed here (spec "count", else 1 or 2 by the seed: human, "dois gatos") and each one's coat
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.get("seed", 7)) * 7919 + 13
	var n: int = spec.get("count", 1 + int(rng.randf() < 0.45))
	var cs: Array = COATS.get(m.pet, COATS[&"gato"]).duplicate()
	if spec.has("coat"):
		m.coats.append(spec["coat"])
	for k in n - m.coats.size():
		if cs.is_empty():
			cs = COATS.get(m.pet, COATS[&"gato"]).duplicate()
		m.coats.append(cs.pop_at(rng.randi() % cs.size()))
	m.coat = m.coats[0]
	level.add_child(m)
	return m


## One room: hair everywhere, denser at a corner hotspot (the pet bed), and a muddy walk from the
## room's door side to the hotspot and back out. For tests and prints; HouseGen passes its own spec.
static func attach_room(level: Node, room: String, pet_kind := &"gato", seed := 7) -> PetMess:
	var patch: FloorPatch
	for n: Node in level.find_children("*", "FloorPatch", true, false):
		if (n as FloorPatch).display_name == room:
			patch = n
			break
	if patch == null:
		return null
	var c := patch.global_position
	var h := patch.size * 0.5
	var r := Rect2(Vector2(c.x - h.x, c.z - h.y), patch.size)
	var hot := Vector3(c.x + h.x * 0.6, 0, c.z - h.y * 0.6)
	var walk := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var a := Vector3(c.x - h.x * 0.85, 0, c.z + h.y * 0.5)
	for i in 7:  # a lazy S curve: in from the left, over to the bed
		var t := i / 6.0
		var p := a.lerp(hot, t)
		p += Vector3(0, 0, sin(t * PI * 1.5) * h.y * 0.35 + rng.randf_range(-0.05, 0.05))
		walk.append(p)
	return attach(level, {"rects": [r], "hot": hot, "paths": [walk], "pet": pet_kind, "seed": seed})


func _ready() -> void:
	add_to_group(GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.seed = int(_spec.get("seed", 7))
	var rects: Array = _spec.get("rects", [])
	if rects.is_empty() and _spec.has("room"):
		for n: Node in get_parent().find_children("*", "FloorPatch", true, false):
			var fp := n as FloorPatch
			if fp.display_name == _spec["room"]:
				rects.append(Rect2(Vector2(fp.global_position.x - fp.size.x * 0.5, fp.global_position.z - fp.size.y * 0.5), fp.size))
	if rects.is_empty():
		return
	_bounds = rects[0]
	for r: Rect2 in rects:
		_bounds = _bounds.merge(r)
	# props need a physics frame to be queryable before scattering around them
	await get_tree().physics_frame
	await get_tree().physics_frame
	_scatter_strands(rects)
	_scatter_tufts(rects)
	_stamp_prints(_spec.get("paths", []))
	_total = _s_pos.size() + _t_pos.size() + _p_pos.size()
	_left = _total


func total() -> int:
	return _total


func remaining() -> int:
	return _left


func fraction() -> float:
	return 1.0 if _total == 0 else 1.0 - float(_left) / float(_total)


## For the HUD room bar: [cleared, total] of the pet mess inside a world XZ rect (a FloorPatch
## footprint). Strands and prints by where they lie; tufts by where they are NOW (human: pushing one
## into the next room dirties that room and cleans the one it left).
func count_in(r: Rect2) -> Vector2i:
	var done := 0
	var all := 0
	for i in _s_pos.size():
		if r.has_point(_room_pt(_s_home_pos[i], i, 0)):
			all += 1
			if _s_t[i] >= 0.0: done += 1
	for i in _t_pos.size():
		if r.has_point(_room_pt(_t_pos[i], i, 1)):
			all += 1
			if _t_t[i] >= 0.0: done += 1
	for i in _p_pos.size():
		if r.has_point(_room_pt(_p_pos[i], i, 2)):
			all += 1
			if _p_hp[i] <= 0.0: done += 1
	return Vector2i(done, all)


## Same as count_in, by kind: {pelo: Vector2i(cleared, total), bolinha: ..., patinha: ...} (HUD sub-rows).
func kinds_in(r: Rect2) -> Dictionary:
	var out := {&"pelo": Vector2i.ZERO, &"bolinha": Vector2i.ZERO, &"patinha": Vector2i.ZERO}
	for i in _s_pos.size():
		if r.has_point(_room_pt(_s_home_pos[i], i, 0)):
			out[&"pelo"] += Vector2i(1 if _s_t[i] >= 0.0 else 0, 1)
	for i in _t_pos.size():
		if r.has_point(_room_pt(_t_pos[i], i, 1)):
			out[&"bolinha"] += Vector2i(1 if _t_t[i] >= 0.0 else 0, 1)
	for i in _p_pos.size():
		if r.has_point(_room_pt(_p_pos[i], i, 2)):
			out[&"patinha"] += Vector2i(1 if _p_hp[i] <= 0.0 else 0, 1)
	return out



## Counts by kind still on the floor: {pelo, bolinha, patinha} (for the scanner / HUD).
func kinds_left() -> Dictionary:
	var out := {&"pelo": 0, &"bolinha": 0, &"patinha": 0}
	for t in _s_t:
		if t < 0.0: out[&"pelo"] += 1
	for t in _t_t:
		if t < 0.0: out[&"bolinha"] += 1
	for hp in _p_hp:
		if hp > 0.0: out[&"patinha"] += 1
	return out


# --- placement ---------------------------------------------------------------------------

## True when a robot could sit at p: nothing solid in a robot-high disc there.
func _free(p: Vector3, r := 0.05) -> bool:
	var sp := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = r
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, maxf(0.06, r + 0.015), p.z))  # clear of the floor collider
	q.collision_mask = 1 | (1 << 5)  # props and walls + rug slabs (layer 6): nothing under a rug
	return sp.intersect_shape(q, 1).is_empty()


func _scatter_strands(rects: Array) -> void:
	var hot: Vector3 = _spec.get("hot", Vector3.INF)
	var pts: Array[Vector3] = []
	for r: Rect2 in rects:
		var area := r.size.x * r.size.y
		var n := int(area * STRANDS_PER_M2 * _pets())
		if hot != Vector3.INF:
			n += int(HOT_EXTRA * PI * HOT_R * HOT_R * 0.35)
		var tries := 0
		while pts.size() < n and tries < n * 6:
			tries += 1
			var p := Vector3(_rng.randf_range(r.position.x + 0.04, r.end.x - 0.04), 0, _rng.randf_range(r.position.y + 0.04, r.end.y - 0.04))
			# denser near the hotspot: rejection sampling on the falloff
			var keep := STRANDS_PER_M2
			if hot != Vector3.INF:
				var d := Vector2(p.x - hot.x, p.z - hot.z).length()
				keep += HOT_EXTRA * pow(clampf(1.0 - d / HOT_R, 0.0, 1.0), 1.5)
			if _rng.randf() * (STRANDS_PER_M2 + HOT_EXTRA) > keep:
				continue
			if _rng.randf() < WALL_BIAS:  # drifted to the baseboard of the nearest side
				var dl := p.x - r.position.x; var dr := r.end.x - p.x
				var dt := p.z - r.position.y; var db := r.end.y - p.z
				var m := minf(minf(dl, dr), minf(dt, db))
				var off := _rng.randf_range(0.03, 0.08)
				if m == dl: p.x = r.position.x + off
				elif m == dr: p.x = r.end.x - off
				elif m == dt: p.z = r.position.y + off
				else: p.z = r.end.y - off
			if _free(p, 0.03):
				pts.append(p)
	var count := pts.size()
	_s_pos.resize(count); _s_yaw.resize(count); _s_len.resize(count); _s_t.resize(count)
	_s_home_pos = PackedVector3Array(pts)
	_s_buf.resize(count * STRIDE)
	for i in count:
		_s_pos[i] = pts[i] + Vector3(0, 0.0025 + _rng.randf() * 0.001, 0)
		_s_yaw[i] = _rng.randf() * TAU
		_s_len[i] = _rng.randf_range(WISP_LEN.x, WISP_LEN.y)
		_s_t[i] = -1.0
		var coat: Color = coats[_rng.randi() % coats.size()]
		var c := coat.lightened(_rng.randf_range(-0.05, 0.15)) if _rng.randf() < 0.7 else coat.darkened(_rng.randf_range(0.05, 0.25))
		var j := i * STRIDE
		_s_buf[j + 12] = c.r; _s_buf[j + 13] = c.g; _s_buf[j + 14] = c.b; _s_buf[j + 15] = 1.0
		_s_buf[j + 16] = _rng.randf_range(-1.0, 1.0)  # bend
		_s_buf[j + 17] = _rng.randf()                  # per-wisp seed (hair offsets in the shader)
		_write_strand(i, 1.0, 0.0)
	_s_mm = _make_mm("Strands", count, _quad(), preload("res://assets/shaders/pet_hair.gdshader"), _s_buf)
	_s_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _scatter_tufts(rects: Array) -> void:
	var hot: Vector3 = _spec.get("hot", Vector3.INF)
	var pts: Array[Vector3] = []
	for r: Rect2 in rects:
		var n := maxi(int(r.size.x * r.size.y * TUFTS_PER_M2 * _pets()), 2)
		var tries := 0
		while pts.size() < n and tries < 60:
			tries += 1
			var p := Vector3(_rng.randf_range(r.position.x + 0.15, r.end.x - 0.15), 0, _rng.randf_range(r.position.y + 0.15, r.end.y - 0.15))
			if hot != Vector3.INF and _rng.randf() < 0.4:  # some by the bed
				p = hot + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
				p.x = clampf(p.x, r.position.x + 0.1, r.end.x - 0.1)
				p.z = clampf(p.z, r.position.y + 0.1, r.end.y - 0.1)
			if _free(p, 0.06):
				pts.append(p)
	var count := pts.size()
	_t_pos.resize(count); _t_vel.resize(count); _t_r.resize(count); _t_roll.resize(count); _t_t.resize(count)
	_t_home = PackedVector3Array(pts)
	_t_buf.resize(count * STRIDE)
	for i in count:
		_t_r[i] = _rng.randf_range(TUFT_R.x, TUFT_R.y)
		_t_pos[i] = pts[i] + Vector3(0, _t_r[i] * 0.7, 0)
		_t_vel[i] = Vector3.ZERO
		_t_roll[i] = _rng.randf() * TAU
		_t_t[i] = -1.0
		var c := (coats[_rng.randi() % coats.size()] as Color).lerp(Color(0.72, 0.7, 0.68), 0.15)  # hair + a little house dust
		var j := i * STRIDE
		_t_buf[j + 12] = c.r; _t_buf[j + 13] = c.g; _t_buf[j + 14] = c.b; _t_buf[j + 15] = 1.0
		_t_buf[j + 16] = _rng.randf()
		_write_tuft(i, 1.0)
	_t_mm = _make_mm("Tufts", count, _tangle_mesh(), preload("res://assets/shaders/pet_tuft.gdshader"), _t_buf)


func _stamp_prints(paths: Array) -> void:
	var size: float = PRINT_SIZE.get(pet, 0.045)
	var step: float = PRINT_STEP.get(pet, 0.11)
	var gap: float = PRINT_GAP.get(pet, 0.035)
	var pts: Array[Vector3] = []
	var yaws: Array[float] = []
	for path: PackedVector3Array in paths:
		var side := 1.0
		var carry := 0.0
		for k in range(1, path.size()):
			var a := path[k - 1]
			var b := path[k]
			var seg := Vector3(b.x - a.x, 0, b.z - a.z)
			var L := seg.length()
			if L < 0.001:
				continue
			var dir := seg / L
			var right := dir.cross(Vector3.UP)
			var s := carry
			while s < L:
				var p := a + dir * s + right * gap * side + Vector3(_rng.randf_range(-0.006, 0.006), 0, _rng.randf_range(-0.006, 0.006))
				if _free(p, 0.04):
					pts.append(p)
					yaws.append(atan2(-dir.x, -dir.z) + _rng.randf_range(-0.15, 0.15))
				side = -side
				s += step
				carry = s - L
	var count := pts.size()
	_p_pos.resize(count); _p_yaw.resize(count); _p_hp.resize(count); _p_pop.resize(count)
	_p_buf.resize(count * STRIDE)
	for i in count:
		_p_pos[i] = pts[i] + Vector3(0, 0.0018, 0)
		_p_yaw[i] = yaws[i]
		_p_hp[i] = 1.0
		_p_pop[i] = -1.0
		var c := MUD.lightened(_rng.randf_range(-0.04, 0.06))
		var j := i * STRIDE
		_p_buf[j + 12] = c.r; _p_buf[j + 13] = c.g; _p_buf[j + 14] = c.b; _p_buf[j + 15] = 1.0
		_p_buf[j + 16] = 1.0                       # hp (alpha)
		_p_buf[j + 17] = _rng.randf()              # seed (mud edge noise)
		_p_buf[j + 18] = 1.0 if pet == &"cachorro" else 0.0  # dog prints show claw dots
		_write_print(i, size, 1.0)
	_p_mm = _make_mm("PawPrints", count, _quad(), preload("res://assets/shaders/pet_paw.gdshader"), _p_buf)
	_p_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _quad() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.orientation = PlaneMesh.FACE_Y
	return q


func _make_mm(n: String, count: int, mesh: Mesh, shader: Shader, buf: PackedFloat32Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	if count > 0:
		mm.buffer = buf
	var inst := MultiMeshInstance3D.new()
	inst.name = n
	inst.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = shader
	inst.material_override = mat
	inst.custom_aabb = AABB(Vector3(_bounds.position.x, -0.1, _bounds.position.y), Vector3(_bounds.size.x, 0.6, _bounds.size.y)).grow(1.0)
	add_child(inst)
	return inst


# --- per frame ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _total == 0 or _done:
		return
	if _robot == null or not is_instance_valid(_robot):
		_robot = get_tree().get_first_node_in_group(&"robot") as Robot
		if _robot == null:
			return
	var rp := _robot.global_position
	var grounded := not _robot.rug_here and not _robot.is_hopping()
	_step_strands(rp, grounded, delta)
	_step_tufts(rp, grounded, delta)
	_step_prints(rp, grounded, delta)
	if _left <= 0 and not _done:
		_done = true
		cleared.emit()


func _gone(kind: StringName) -> void:
	_left -= 1
	item_gone.emit(kind)


func _step_strands(rp: Vector3, grounded: bool, delta: float) -> void:
	var dirty := false
	var eat := Robot.RADIUS * EAT_R
	var suck := _robot.suctioning and grounded
	var fwd := -_robot.global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	for i in _s_pos.size():
		var t := _s_t[i]
		if t >= SUCK_T:
			continue
		if t < 0.0:
			if not grounded:
				continue
			var dv := Vector2(_s_pos[i].x - rp.x, _s_pos[i].z - rp.z)
			var d := dv.length()
			# Aspirar (Água + SQUARE) pulls loose hair from the front cone too (human)
			var pulled := suck and d < SUCK_REACH and d > 0.001 and Vector3(dv.x, 0, dv.y).dot(fwd) / d > SUCK_CONE
			if d > eat and not pulled:
				continue
			_s_t[i] = 0.0
			t = 0.0
		# sucked: a little lift (anticipation), then a spiral into the mouth, shrinking
		t += delta
		_s_t[i] = t
		var u := clampf(t / SUCK_T, 0.0, 1.0)
		if u >= 1.0:
			_write_strand(i, 0.0, 0.0)
			_gone(&"pelo")
		else:
			var to := Vector3(rp.x, 0.02, rp.z) - _s_pos[i]
			_s_pos[i] += to * (1.0 - exp(-10.0 * delta)) * u
			_s_pos[i].y = 0.003 + sin(u * PI) * 0.025
			_s_yaw[i] += 18.0 * delta
			_write_strand(i, 1.0 - u * u, sin(u * PI) * 1.2)
		dirty = true
	if dirty:
		_s_mm.multimesh.buffer = _s_buf


func _step_tufts(rp: Vector3, grounded: bool, delta: float) -> void:
	var dirty := false
	var rv := Vector3(_robot.velocity.x, 0, _robot.velocity.z)
	var speed := rv.length()
	var fwd := -_robot.global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	var suck := _robot.suctioning and grounded
	var space := get_world_3d().direct_space_state
	for i in _t_pos.size():
		if _t_t[i] >= 0.0:
			if _t_t[i] < 1.0:
				_t_t[i] += delta
				_gulp_tuft(i, rp, delta)
				dirty = true
			continue
		var p := _t_pos[i]
		var v := _t_vel[i]
		var d := Vector3(p.x - rp.x, 0, p.z - rp.z)
		var dist := d.length()
		var out := d / dist if dist > 0.001 else fwd
		var body := Robot.RADIUS + _t_r[i]
		# Aspirar: drawn in from the front cone, eaten at the mouth
		if suck and dist < SUCK_REACH and out.dot(fwd) > SUCK_CONE:
			v += -out * SUCK_PULL * (1.0 - dist / SUCK_REACH * 0.6) * delta
			if dist < body + 0.01:
				_t_t[i] = 0.0
				_gone(&"bolinha")
				dirty = true
				continue
		elif grounded and dist < body + BOW and speed > 0.05:
			# bow wave: the air the bumper shoves rolls the fluff ahead (it never quite gets caught)
			var k := 1.0 - clampf((dist - body) / BOW, 0.0, 1.0)
			var ahead := maxf(out.dot(rv / speed), 0.0)
			v += (out * 0.7 + rv / speed * 0.5) * BOW_PUSH * speed * k * (0.3 + 0.7 * ahead) * delta * 10.0
		if dist < body:  # never inside the bumper
			p += out * (body - dist)
		var f := exp(-TUFT_FRICTION * delta)
		v *= f
		if v.length() < 0.003:
			if _t_vel[i] != Vector3.ZERO:
				_t_vel[i] = Vector3.ZERO
				_t_pos[i] = p
				_write_tuft(i, 1.0)
				dirty = true
			continue
		var np := p + v * delta
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(p.x, 0.04, p.z), Vector3(np.x, 0.04, np.z) + v.normalized() * _t_r[i], 1, [_robot.get_rid()]))
		if not hit.is_empty():
			# pinned against a wall with the robot right behind it: the vacuum gets it
			if grounded and dist < body + 0.03:
				_t_t[i] = 0.0
				_gone(&"bolinha")
				dirty = true
				continue
			var n: Vector3 = hit.normal
			n.y = 0.0
			n = n.normalized()
			v -= n * minf(v.dot(n), 0.0) * 1.5
			v *= 0.6
			np = p
		np.x = clampf(np.x, _bounds.position.x, _bounds.end.x)
		np.z = clampf(np.z, _bounds.position.y, _bounds.end.y)
		_t_roll[i] += Vector2(np.x - p.x, np.z - p.z).length() / _t_r[i]
		_t_pos[i] = np
		_t_vel[i] = v
		_write_tuft(i, 1.0)
		dirty = true
	if dirty:
		_t_mm.multimesh.buffer = _t_buf


func _step_prints(rp: Vector3, grounded: bool, delta: float) -> void:
	var dirty := false
	var size: float = PRINT_SIZE.get(pet, 0.045)
	var wiping := _robot.mopping and grounded and _robot.product in LIQUIDS
	var speed := Vector2(_robot.velocity.x, _robot.velocity.z).length()
	for i in _p_pos.size():
		if _p_pop[i] >= 0.0:
			if _p_pop[i] < 0.3:
				_p_pop[i] += delta
				var u := clampf(_p_pop[i] / 0.3, 0.0, 1.0)
				# the last flake: a quick swell then gone (anticipation -> pop)
				var k := 1.0 + 0.25 * sin(u * PI)
				_p_buf[i * STRIDE + 16] = 0.35 * (1.0 - u)
				_write_print(i, size, k if u < 1.0 else 0.0)
				dirty = true
			continue
		if not wiping or _p_hp[i] <= 0.0:
			continue
		var d := Vector2(_p_pos[i].x - rp.x, _p_pos[i].z - rp.z).length()
		if d > Robot.RADIUS:
			continue
		# a moving mop scrubs faster than one parked on top
		_p_hp[i] -= MOP_RATE * (0.4 + 0.6 * clampf(speed / 0.5, 0.0, 1.0)) * delta
		if _p_hp[i] <= 0.35:
			_p_hp[i] = 0.0
			_p_pop[i] = 0.0
			_gone(&"patinha")
		_p_buf[i * STRIDE + 16] = maxf(_p_hp[i], 0.35)
		dirty = true
	if dirty:
		_p_mm.multimesh.buffer = _p_buf


func _gulp_tuft(i: int, rp: Vector3, delta: float) -> void:
	var u := clampf(_t_t[i] / 0.35, 0.0, 1.0)
	_t_pos[i] = _t_pos[i].lerp(Vector3(rp.x, 0.02, rp.z), 1.0 - exp(-14.0 * delta))
	# anticipation: swell, then stretch toward the mouth and vanish
	var k := 1.0 + 0.3 * sin(u / 0.3 * PI) if u < 0.3 else pow(1.0 - (u - 0.3) / 0.7, 1.4)
	_write_tuft(i, maxf(k, 0.0) if u < 1.0 else 0.0)
	if u >= 1.0:
		_t_t[i] = 9.0


# --- buffers -----------------------------------------------------------------------------

func _put(buf: PackedFloat32Array, i: int, b: Basis, o: Vector3) -> void:
	var j := i * STRIDE
	buf[j] = b.x.x; buf[j + 1] = b.y.x; buf[j + 2] = b.z.x; buf[j + 3] = o.x
	buf[j + 4] = b.x.y; buf[j + 5] = b.y.y; buf[j + 6] = b.z.y; buf[j + 7] = o.y
	buf[j + 8] = b.x.z; buf[j + 9] = b.y.z; buf[j + 10] = b.z.z; buf[j + 11] = o.z


func _write_strand(i: int, k: float, tilt: float) -> void:
	var s := _s_len[i] * maxf(k, 0.0001)
	var b := Basis(Vector3.UP, _s_yaw[i]) * Basis(Vector3.RIGHT, tilt)
	_put(_s_buf, i, b.scaled(Vector3(s, s, s)), _s_pos[i])


func _write_tuft(i: int, k: float) -> void:
	var r := _t_r[i] * maxf(k, 0.0001)
	# rolling wobble: squash when the roll angle crosses a flat side (fluff is not a ball)
	var w := 1.0 + 0.12 * sin(_t_roll[i] * 2.0)
	var b := Basis(Vector3.UP, _t_roll[i] * 0.3 + _t_buf[i * STRIDE + 16] * TAU)
	_put(_t_buf, i, b.scaled(Vector3(r * w, r * 0.72 / w, r * w)), _t_pos[i])


func _write_print(i: int, size: float, k: float) -> void:
	var s := size * maxf(k, 0.0001)
	_put(_p_buf, i, Basis(Vector3.UP, _p_yaw[i]).scaled(Vector3(s, s, s)), _p_pos[i])


## A tuft = a loose tangle of hair cards crossing through the centre (human: the ball read as a
## potato). 9 unit quads at scattered orientations; UV2.x carries a per-card seed for the shader's
## curls, and the normals point out from the centre so the tangle shades like a soft ball.
static func _tangle_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var b := Basis.from_euler(Vector3(rng.randf() * PI, rng.randf() * TAU, rng.randf() * PI))
		var c := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		var s := rng.randf()
		var v: Array[Vector3] = []
		for q: Vector2 in c:
			v.append(b * Vector3(q.x, q.y, 0.0))
		for idx in [0, 1, 2, 0, 2, 3]:
			var q: Vector2 = c[idx]
			st.set_uv(q * 0.5 + Vector2(0.5, 0.5))
			st.set_uv2(Vector2(s, 0.0))
			st.set_normal((v[idx] + b.z * 0.4).normalized())
			st.add_vertex(v[idx])
	return st.commit()


func _pets() -> float:
	return float(maxi(coats.size(), 1))


var _rects: Array[Rect2] = []                  ## the level's FloorPatch footprints (rooms), cached
var _snap := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]  ## strands / tufts / prints: snapped room point (cache; tufts live)

## The point a piece counts at for the HUD room bars: where it lies, pulled into the nearest room
## footprint when it lies in none (human: paw prints in a doorway, inside the wall thickness, were in no
## room, so a room read 100% with prints left). Strands and prints never move: cached.
func _room_pt(p: Vector3, i: int, kind: int) -> Vector2:
	var cache: PackedVector2Array = _snap[kind]
	if kind != 1 and i < cache.size() and cache[i].x != INF:
		return cache[i]
	if _rects.is_empty():
		for fp: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
			_rects.append(Rect2(fp.global_position.x - fp.size.x * 0.5, fp.global_position.z - fp.size.y * 0.5, fp.size.x, fp.size.y))
	var q := Vector2(p.x, p.z)
	var best := q
	var bd := INF
	for r: Rect2 in _rects:
		if r.has_point(q):
			best = q
			bd = 0.0
			break
		var c := Vector2(clampf(q.x, r.position.x + 0.01, r.end.x - 0.01), clampf(q.y, r.position.y + 0.01, r.end.y - 0.01))
		var d := c.distance_squared_to(q)
		if d < bd:
			bd = d
			best = c
	if kind != 1:
		if cache.size() <= i:
			var n := cache.size()
			cache.resize(i + 1)
			for k in range(n, i + 1):
				cache[k] = Vector2(INF, INF)
		cache[i] = best
		_snap[kind] = cache
	return best


## Pet mess still on the floor inside these patches' footprints, over every PetMess in the tree (0 = none
## or no pet). For room / level completion: a room is not done while this is > 0 (human: a bedroom read
## done with paw prints left).
static func left_in_patches(tree: SceneTree, patches: Array) -> int:
	var n := 0
	for pm: PetMess in tree.get_nodes_in_group(GROUP):
		for p: FloorPatch in patches:
			var c := pm.count_in(Rect2(p.global_position.x - p.size.x * 0.5, p.global_position.z - p.size.y * 0.5, p.size.x, p.size.y))
			n += c.y - c.x
	return n
