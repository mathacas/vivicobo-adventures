class_name RobotScraper
extends Node3D
## Raspar (Thinner + SQUARE, Robot.scraping): a wide scraper bar lying across the front of the robot,
## curved to hug the bumper (about body-width), slides out a little and scrapes with a quick
## back-and-forth (human: no spatula shape, a simple wider bar across the front, flush with the
## bumper, barely sticking out). Child of the robot's visual pivot (_body), so it leans and bounces
## with it. Procedural for now: one smooth rounded bar in the thinner's orange with a metal edge at
## the floor, both built once as arc meshes (_arc_mesh) and scaled to the current radius.
## Animation (Disney): on press the robot leans back and the bar tucks in (anticipation), then it
## thrusts out on an under-damped spring (overshoot, settle) while the body dips its nose; while held
## the bar jitters back and forth and wobbles (the scrape), the nose bobbing with it; on release it
## springs back in and the body settles. Robot._animate_body adds lean() to its pitch target.
## Gameplay: the bar scrapes off StuckSpots (gum, stickers, tape; no thinner needed) and dried paint
## where the thinner has softened it (still wet), fast. Over a stuck spot the robot crawls, then the
## spot is held under the bar (sticky anchor, hold()): pushing forward cannot pass it until it is
## fully off, then a release pop (nose-up dip, lurch forward, settle). Backing off, steering away
## or letting go of SQUARE frees it.
##   tick(robot, on, now, delta) each physics step; lean() -> extra body pitch (+ = nose up).

const R_IN := 0.125          ## m: bar radius when tucked (hidden under the shell)
const R_OUT := 0.178         ## m: bar radius when out: flush with the 17 cm bumper, barely sticks out
const HALF := 0.72           ## rad: half the arc (chord ~ 0.23 m across the front)
const BAR_DR := 0.011        ## m: bar half depth (radial)
const BAR_DH := 0.009        ## m: bar half height
const Y := 0.013             ## m: bar centre height
const DEPTH := 0.03          ## m: reach in front of the bar line
const BEHIND := 0.07         ## m: it keeps gripping this far behind the line (under the bumper)
const WIND_UP := 0.09        ## s of anticipation (tuck in, lean back)
const K := 240.0             ## extension spring stiffness
const C := 14.0              ## damping (one soft overshoot)
const JITTER_HZ := 6.5       ## scrape strokes per second
const JITTER_M := 0.009      ## m: stroke length
const LEAN_BACK := 0.1       ## rad nose-up during the anticipation
const LEAN_FWD := -0.13      ## rad nose-down while scraping
const STUCK_RATE := 1.1      ## StuckSpot hp scraped per second (StuckSpot scales it: dry vs softened)
const PAINT_RATE := 3.0      ## FloorPatch.clean mop_power per second on softened (wet) dried paint
const PAINT_PTS := [-0.5, 0.0, 0.5]  ## rad along the arc where dried paint is scraped
const PAINT_R := 0.06        ## m: scrape radius at each of those points
const BAR := Color(1.0, 0.55, 0.25)  # DirtKinds.PRODUCTS thinner orange
const PARTS := "res://assets/models/robot/robot_parts.glb"
const GRIP_SPEED := 0.06     ## drive speed x while the bar grips gum / tape / a sticker (a crawl)
const GRIP_JUDDER := 1.2     ## extra stroke and nose-bob amplitude x grip (the resistance)
const POP_ANTIC := 0.07      ## s: nose-up dip before the release lurch
const POP_TIME := 0.32       ## s: whole release pop (dip + lurch + settle)
const LURCH := 0.8           ## extra drive speed x at the top of the lurch

var ext := 0.0               ## 0 tucked .. 1 out (overshoots a little)
var _ext_v := 0.0
var _on := false
var _wind := 0.0
var _t := 0.0
var _jit := 0.0              ## 0..1 eased scrape jitter amount
var _lean := 0.0
var _lean_v := 0.0
var _r := R_IN               ## current bar radius (jitter included)
var _arm: Node3D
## 0..1 eased: how much stuck stuff (StuckSpot) the bar is fighting right now. Drives the crawl
## (speed_mult), a harder judder, and the strain sound (signal strain; audio hooks it).
var grip := 0.0
var _grip_want := 0.0
var _straining := false
signal strain(on: bool)
var _anchor: StuckSpot       ## the spot held under the bar (sticky anchor), null = none
var _pop_t := -1.0           ## s since a held spot came off (the release pop), -1 = idle


## The held spot left the bar's grip window (the robot backed off or steered away).
func _anchor_far(robot: Node3D) -> bool:
	var l := robot.global_transform.affine_inverse() * _anchor.global_position
	var d := Vector2(l.x, l.z).length()
	return d - _r > DEPTH + _anchor.radius + 0.02 or _r - d > BEHIND + _anchor.radius \
		or absf(atan2(l.x, -l.z)) > HALF + _anchor.radius / maxf(_r, 0.01)


func _ready() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.86, 0.88, 0.92)
	metal.metallic = 1.0
	metal.roughness = 0.22
	var paint := StandardMaterial3D.new()
	paint.albedo_color = BAR
	paint.roughness = 0.4
	paint.emission_enabled = true  # reads in the shade under the bumper
	paint.emission = BAR * 0.12
	_arm = Node3D.new()
	_arm.name = "Bar"
	add_child(_arm)
	# the Blender bar (robot_parts.glb object "Scraper", modelled in robot space at R_OUT) when it
	# exists; else the procedural one
	var parts := (load(PARTS) as PackedScene).instantiate() if ResourceLoader.exists(PARTS) else null
	var model := parts.find_child("Scraper", true, false) as MeshInstance3D if parts else null
	if model:
		var m := MeshInstance3D.new()
		m.mesh = model.mesh
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arm.add_child(m)
	else:
		_add(_arc_mesh(R_OUT, BAR_DR, BAR_DH, Y), paint)
		_add(_arc_mesh(R_OUT + BAR_DR * 0.9, 0.006, 0.0012, 0.0014), metal)  # the scraping edge, on the floor
	if parts:
		parts.free()
	_arm.visible = false


func _add(mesh: Mesh, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm.add_child(m)


## A smooth rounded band along the front arc (radius r0, -HALF..HALF): rounded-box profile of half
## depth dr and half height dh at height y, tapering to round ends.
static func _arc_mesh(r0: float, dr: float, dh: float, y: float) -> ArrayMesh:
	const N := 28  # along the arc
	const M := 12  # around the profile
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for i in N + 1:
		var u := float(i) / N
		var a := lerpf(-HALF, HALF, u)
		var dir := Vector3(sin(a), 0.0, -cos(a))  # forward is -Z
		var end := sqrt(clampf(1.0 - pow(absf(u * 2.0 - 1.0), 8.0), 0.0, 1.0))  # round ends
		var ring := PackedVector3Array()
		for j in M:
			var t := TAU * float(j) / M
			var c := cos(t)
			var s := sin(t)
			# superellipse: a soft rounded box
			var px := signf(c) * pow(absf(c), 0.5) * dr * maxf(end, 0.08)
			var py := signf(s) * pow(absf(s), 0.5) * dh * maxf(end, 0.08)
			ring.append(dir * (r0 + px) + Vector3(0, y + py, 0))
		rings.append(ring)
	for i in N:
		for j in M:
			var j2 := (j + 1) % M
			var a0 := rings[i][j]
			var a1 := rings[i][j2]
			var b0 := rings[i + 1][j]
			var b1 := rings[i + 1][j2]
			st.add_vertex(a0); st.add_vertex(b0); st.add_vertex(a1)
			st.add_vertex(a1); st.add_vertex(b0); st.add_vertex(b1)
	st.generate_normals()
	return st.commit()


## Extra body pitch for Robot._animate_body (+ = nose up).
func lean() -> float:
	return _lean


## Drive speed multiplier for Robot: crawls while the bar grips stuck stuff, and a short lurch
## forward right after a held spot lets go (the pop).
func speed_mult() -> float:
	return lerpf(1.0, GRIP_SPEED, grip) * (1.0 + LURCH * _lurch())


## Robot velocity filter (sticky anchor, human: the robot stops over the spot until it is fully
## scraped off): while a StuckSpot is held under the bar, the part of the velocity that pushes on
## through it is removed. Backing off, steering away or letting go of SQUARE still work.
func hold(robot: Node3D, vel: Vector3) -> Vector3:
	if not is_instance_valid(_anchor) or not _anchor.is_in_group(StuckSpot.GROUP):
		return vel
	var to := _anchor.global_position - robot.global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.001 or d > _r + _anchor.radius * 0.25:
		return vel  # not at the bar yet: only the crawl
	var dir := to / d
	var along := vel.dot(dir)
	if along > 0.0:
		vel -= dir * along
	return vel


## True while a stuck spot is held under the bar (the robot cannot push on through it).
func anchored() -> bool:
	return is_instance_valid(_anchor) and _anchor.is_in_group(StuckSpot.GROUP)


## 0..1..0 bump of the release lurch (after the anticipation dip).
func _lurch() -> float:
	if _pop_t < POP_ANTIC:
		return 0.0
	return sin(clampf((_pop_t - POP_ANTIC) / (POP_TIME - POP_ANTIC), 0.0, 1.0) * PI)


## 0..1: how far the bar is out (the scrape needs it out).
func amount() -> float:
	return clampf(ext, 0.0, 1.0)


func tick(robot: Node3D, on: bool, now: float, delta: float) -> void:
	if on and not _on:
		_wind = WIND_UP
	_on = on
	_t += delta
	var target := 0.0
	var lean_target := 0.0
	if _on:
		if _wind > 0.0:
			_wind -= delta
			target = -0.25        # anticipation: tuck in
			lean_target = LEAN_BACK
		else:
			target = 1.0
			lean_target = LEAN_FWD
	_ext_v += (K * (target - ext) - C * _ext_v) * delta
	ext = clampf(ext + _ext_v * delta, -0.3, 1.25)
	_jit = lerpf(_jit, 1.0 if _on and _wind <= 0.0 and ext > 0.6 else 0.0, 1.0 - exp(-10.0 * delta))
	# the sticky anchor: let go when SQUARE is released or the robot steered away; when the held spot
	# comes off, the pop: a quick nose-up dip (anticipation), then a lurch forward and settle
	if _anchor != null:
		if not is_instance_valid(_anchor) or not _anchor.is_in_group(StuckSpot.GROUP):
			_anchor = null
			_pop_t = 0.0
			grip = 0.0
			_grip_want = 0.0
		elif not _on or _anchor_far(robot):
			_anchor = null
	if _pop_t >= 0.0:
		_pop_t += delta
		if _pop_t < POP_ANTIC:
			lean_target = LEAN_BACK * 0.9
		elif _pop_t < POP_TIME:
			lean_target = LEAN_FWD * 1.6 * _lurch() + LEAN_FWD
		else:
			_pop_t = -1.0
	# grip on stuck stuff: bites in fast, lets go fast once it is clear (or the bar is in)
	grip = lerpf(grip, _grip_want if _on else 0.0, 1.0 - exp(-(14.0 if _grip_want > grip else 8.0) * delta))
	_grip_want = 0.0
	var straining := grip > 0.3
	if straining != _straining:
		_straining = straining
		strain.emit(straining)
	# resistance: faster, harder strokes and a jerky nose while it fights the gum
	_t += delta * grip * 0.6
	var stroke := sin(_t * TAU * JITTER_HZ)
	var hard := 1.0 + grip * GRIP_JUDDER
	lean_target += stroke * 0.014 * _jit * hard  # the nose bobs with each stroke
	_lean_v += (300.0 * (lean_target - _lean) - 18.0 * _lean_v) * delta
	_lean += _lean_v * delta
	_arm.visible = ext > 0.03
	_r = lerpf(R_IN, R_OUT, ext) + stroke * JITTER_M * _jit * hard
	# the meshes are built at R_OUT: scale in the floor plane to the current radius; squash and
	# stretch on top (thinner sliding out, a fatter, flatter bar landing past 1) and a little
	# side-to-side wobble while scraping
	var over := maxf(ext - 1.0, 0.0)
	var k := _r / R_OUT
	_arm.basis = Basis(Vector3.UP, sin(_t * TAU * JITTER_HZ * 0.5 + 1.0) * 0.04 * _jit) \
		* Basis.from_scale(Vector3(k * (1.0 + over * 0.3), lerpf(0.6, 1.0, clampf(ext, 0.0, 1.0)) * (1.0 - over * 0.6), k))
	if _jit > 0.3 and amount() > 0.6:
		_scrape(robot, now, delta * _jit)


func _scrape(robot: Node3D, now: float, delta: float) -> void:
	var inv := robot.global_transform.affine_inverse()
	for s: StuckSpot in robot.get_tree().get_nodes_in_group(StuckSpot.GROUP):
		var l := inv * s.global_position
		var d := Vector2(l.x, l.z).length()
		var a := atan2(l.x, -l.z)
		# in front of the bar line, or caught under it: it keeps gripping as the robot crawls on, so the
		# thing comes off before the body rolls over it
		if d - _r < DEPTH + s.radius and _r - d < BEHIND + s.radius and absf(a) < HALF + s.radius / maxf(_r, 0.01):
			s.scrape(STUCK_RATE * float(robot.call(&"scrape_k")) * delta)  # Thinner Plus: the better spatula
			_grip_want = 1.0
			if _anchor == null and s.is_in_group(StuckSpot.GROUP):
				_anchor = s  # sticky: held under the bar until it comes off (hold())
	for fp: FloorPatch in robot.get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if fp.stain_kind != &"tinta_seca":
			continue
		for pa: float in PAINT_PTS:
			var p := robot.global_transform * (Vector3(sin(pa), 0.0, -cos(pa)) * _r)
			p.y = robot.global_position.y
			if fp.contains(p):
				# mop = false: FloorPatch.clean only scrubs the stain where the floor is still wet,
				# i.e. where the thinner already softened it (the combo); dry crust does not budge
				fp.clean(p, PAINT_R, 0.0, false, PAINT_RATE * float(robot.call(&"scrape_k")) * delta, now, 0.0, &"thinner")
