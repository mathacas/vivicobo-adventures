class_name GardenLeaves
extends MultiMeshInstance3D
## Autumn leaves on the lawn, for the Soprador (Cortador + SQUARE; human). The future mini puzzle:
## blow the leaves into the drain (ralo).
##   GardenLeaves.attach(level, area)   scatters leaves on the FloorPatches named `area` (default the
##                                Horta, human) and adds a test drain there (none: nothing happens).
##
## Leaves are kinematic, simulated here (cheap, no physics bodies) and drawn as one MultiMesh
## (garden_leaf.gdshader: two shapes, autumn colours, two-tone, cupped). Instance data goes in as a
## whole buffer (see CleanSparkles).
## - Resting: flat on the soil (or nestled low in grass, half hidden); they only rise when blown.
## - Wind (BlowerFX.gust(), only while Robot.blowing): pushed radially away from the robot, harder
##   when closer; a strong gust lifts them, they tumble and spin, flutter down swaying like a leaf
##   and slide to a stop with friction. A tiny pull toward the robot during the blower's
##   anticipation (Disney: anticipation, then the burst). Dust is not blown (human).
## - The robot's body nudges leaves out of its way. Walls stop them (ray per moving leaf), and
##   invisible borders keep them in their bed (soft bounce; human: never out of the Horta). Hitting a
##   border deflects them along it, away from the corner; resting within EDGE of it they slide softly
##   back in (ease out by friction), so no leaf stays pinned in a corner (human). The push has a
##   sideways swirl (SWIRL), so blowing near a corner sweeps leaves out along the walls.
## - Drain: leaves within CATCH_R (2x the grate) are drawn in with a gentle pull and a swirl; over the
##   grate they spiral in, pop a little and sink away (collected); the grate gulps. `collected` counts.

const STRIDE := 20            ## TRANSFORM_3D (12) + color (4) + custom (4)
const COUNT_PER_M2 := 8.0
const SIZE_MIN := 0.055       ## m, leaf length
const SIZE_MAX := 0.085
const PUSH := 30.0            ## m/s² at the robot's rim at full gust (a puff throws them about a metre)
const LIFT := 11.0             ## m/s² up at full gust: they take off, tumble and flutter down
const SUCK := 0.6             ## m/s² toward the robot during the anticipation
const GRAVITY := 4.5
const FALL_MAX := 0.45        ## m/s terminal fall: they flutter, never drop like stones
const AIR_DRAG := 1.1
const GROUND_FRICTION := 7.0
const GRASS_TOP := 0.03        ## m: resting leaves nestle low in the grass, half hidden by the blades
const DRAIN_R := 0.1          ## m, grate radius
const CATCH_R := 0.2          ## m: leaves this close are drawn in (gentle pull + swirl) and swallowed
const CATCH_PULL := 1.6       ## m/s² toward the grate at its rim, stronger near the centre
const EDGE := 0.38            ## m: a leaf resting this close to its bed's border slides back in: more than the robot's width,
                              ## so it ends up where the robot can get BEHIND it to blow it out (human: stuck in corners)
const EDGE_PULL := 2.6       ## m/s² inward at the border, easing to 0 at EDGE (friction makes it settle)
const SWIRL := 0.35           ## share of the push that goes sideways (the air turns): blows leaves out of corners
const SUCK_CONE := 0.64        ## cos(50°): Aspirar (Robot.suctioning) draws leaves in a short cone in front of the robot
const CLING_GAP := 0.12      ## m: while sucking, a leaf this close to the body (any side; = the mouth gather zone) clings and rides along
const COLORS := [Color(0.93, 0.45, 0.12), Color(0.8, 0.2, 0.1), Color(0.97, 0.7, 0.15),
	Color(0.6, 0.32, 0.12), Color(0.95, 0.55, 0.16)]  # sRGB (the shader converts)

var collected := 0
var drain_pos := Vector3.INF

var _patches: Array[FloorPatch] = []
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _yaw := PackedFloat32Array()
var _yaw_v := PackedFloat32Array()
var _flip := PackedFloat32Array()     ## tumble angle around the leaf's long axis
var _flip_v := PackedFloat32Array()
var _size := PackedFloat32Array()
var _air := PackedByteArray()         ## 1 = airborne
var _gone := PackedFloat32Array()     ## -1 = alive, else seconds into the drain animation
var _cling := PackedFloat32Array()    ## Aspirar: angle around the robot (its own frame) a leaf clings at; NAN = free
var _cling_r := PackedFloat32Array()  ## and its distance from the robot's centre
var _seed := PackedFloat32Array()
var _buf := PackedFloat32Array()
var _drain: Node3D
var _gulp := 0.0
var _rng := RandomNumberGenerator.new()
var _robot: Robot
var _bounds := Rect2()   ## world XZ the leaves stay in: their bed(s)


static func attach(level: Node, area := "Horta") -> GardenLeaves:
	var beds: Array[FloorPatch] = []
	for n: Node in level.find_children("*", "FloorPatch", true, false):
		if (n as FloorPatch).display_name == area:
			beds.append(n)
	if beds.is_empty():
		return null
	var g := GardenLeaves.new()
	g.name = "GardenLeaves"
	g._patches = beds
	level.add_child(g)
	return g


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_rng.seed = 4242
	_bounds = Rect2(Vector2(_patches[0].global_position.x, _patches[0].global_position.z), Vector2.ZERO)
	for p: FloorPatch in _patches:
		_bounds = _bounds.merge(Rect2(Vector2(p.global_position.x - p.size.x * 0.5, p.global_position.z - p.size.y * 0.5), p.size))
	# the test drain: in the middle of the bed, a little toward the house (clear of the fence)
	var lawn := _patches[0]
	drain_pos = lawn.global_position + Vector3(lawn.size.x * 0.1, 0.0, -lawn.size.y * 0.15)
	_build_drain(lawn)
	# leaves: scattered over the bed, away from the drain and the patch rim
	var pts: Array[Vector3] = []
	for p: FloorPatch in _patches:
		var n := int(p.size.x * p.size.y * COUNT_PER_M2)
		for i in n:
			var q := p.global_position + Vector3(_rng.randf_range(-0.42, 0.42) * p.size.x, 0.0, _rng.randf_range(-0.42, 0.42) * p.size.y)
			if Vector2(q.x - drain_pos.x, q.z - drain_pos.z).length() > DRAIN_R * 3.0:
				pts.append(q)
	var count := pts.size()
	_pos.resize(count); _vel.resize(count); _yaw.resize(count); _yaw_v.resize(count)
	_flip.resize(count); _flip_v.resize(count); _size.resize(count); _air.resize(count)
	_gone.resize(count); _seed.resize(count)
	_cling.resize(count); _cling_r.resize(count)
	_cling.fill(NAN)
	_buf.resize(count * STRIDE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.subdivide_width = 4
	q.subdivide_depth = 4
	mm.mesh = q
	mm.instance_count = count
	for i in count:
		_pos[i] = pts[i]
		_vel[i] = Vector3.ZERO
		_yaw[i] = _rng.randf() * TAU
		_yaw_v[i] = 0.0
		_flip[i] = 0.0 if _rng.randf() < 0.8 else PI  # a few lie face down (pale side up)
		_flip_v[i] = 0.0
		_size[i] = _rng.randf_range(SIZE_MIN, SIZE_MAX)
		_air[i] = 0
		_gone[i] = -1.0
		_seed[i] = _rng.randf()
		var c: Color = COLORS[_rng.randi() % COLORS.size()]
		c = c.darkened(_rng.randf_range(0.0, 0.12))
		var j := i * STRIDE
		_buf[j + 12] = c.r; _buf[j + 13] = c.g; _buf[j + 14] = c.b; _buf[j + 15] = 1.0
		_buf[j + 16] = 0.0 if _rng.randf() < 0.55 else 1.0  # shape: oval / maple
		_buf[j + 17] = _rng.randf_range(0.15, 0.45)          # cup
		_pos[i].y = _rest_y(_pos[i])
		_write(i, 1.0)
	mm.buffer = _buf
	multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/garden_leaf.gdshader")
	material_override = mat
	var box := AABB(_patches[0].global_position, Vector3.ZERO)
	for p: FloorPatch in _patches:
		box = box.merge(AABB(p.global_position - Vector3(p.size.x, 0, p.size.y) * 0.5, Vector3(p.size.x, 0.6, p.size.y)))
	custom_aabb = box.grow(2.0)


func _physics_process(delta: float) -> void:
	if _robot == null or not is_instance_valid(_robot):
		_robot = get_tree().get_first_node_in_group(&"robot") as Robot
		if _robot == null:
			return
	var rp := _robot.global_position
	var gust := 0.0
	if _robot.blowing and _robot.blower_fx:
		gust = _robot.blower_fx.gust()
	# Aspirar pulls: the blower's force with the sign flipped, in a front cone (human: gets them out of corners)
	var suck := _robot.suction_fx.amount() if _robot.suctioning and _robot.suction_fx else 0.0
	var fwd := -_robot.global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	var reach: float = _robot.blow_reach() if _robot else BlowerFX.REACH  # farther with "Lâminas e sopro mais longe"
	var space := get_world_3d().direct_space_state
	var rv := Vector3(_robot.velocity.x, 0, _robot.velocity.z)
	var dirty := false
	for i in _pos.size():
		if _gone[i] >= 0.0:
			if _gone[i] < 10.0:
				_gone[i] += delta
				_sink(i, delta)
				dirty = true
			continue
		var p := _pos[i]
		var v := _vel[i]
		var d := Vector3(p.x - rp.x, 0, p.z - rp.z)
		var dist := d.length()
		var out := d / dist if dist > 0.001 else Vector3.RIGHT
		# Aspirar: leaves that reach the body (any side: drawn in, or met while driving or turning) cling
		# around it and travel with it until the button is let go, then stay where they are (human)
		if _robot.suctioning:
			if is_nan(_cling[i]) and dist < Robot.RADIUS + CLING_GAP + _size[i] * 0.3:
				var lo := Basis(Vector3.UP, -_robot.global_rotation.y) * out
				_cling[i] = atan2(lo.x, lo.z)
				_cling_r[i] = maxf(dist, Robot.RADIUS + _size[i] * 0.3)
			if not is_nan(_cling[i]):
				var w := Basis(Vector3.UP, _robot.global_rotation.y) * Vector3(sin(_cling[i]), 0, cos(_cling[i]))
				var tgt := rp + w * _cling_r[i]
				if _bounds.size != Vector2.ZERO:  # they stay in their bed: a clinging leaf scrapes along its border
					tgt.x = clampf(tgt.x, _bounds.position.x, _bounds.end.x)
					tgt.z = clampf(tgt.z, _bounds.position.y, _bounds.end.y)
				tgt.y = _rest_y(tgt) + 0.008  # hugging the ground at the bumper
				_pos[i] = p.lerp(tgt, 1.0 - exp(-20.0 * delta))
				_vel[i] = rv
				_air[i] = 0
				_yaw_v[i] += (_seed[i] - 0.5) * 6.0 * delta  # a little flutter in the airflow
				_yaw[i] += _yaw_v[i] * delta
				_write(i, 1.0)
				dirty = true
				continue
		elif not is_nan(_cling[i]):
			_cling[i] = NAN  # let go: it stays right there
			v = Vector3.ZERO
		# wind: radial, falling off with distance (only while blowing)
		if gust != 0.0 and dist < reach:  # same reach and falloff as the strands on screen
			var k := BlowerFX.falloff(dist)
			if gust > 0.0:
				v += (out + out.cross(Vector3.UP) * SWIRL) * PUSH * gust * k * delta
				if gust * k > 0.15:
					v.y += LIFT * gust * k * delta
					_air[i] = 1
				_yaw_v[i] += (_seed[i] - 0.5) * 60.0 * gust * k * delta
				_flip_v[i] += (8.0 + _seed[i] * 10.0) * gust * k * delta
			else:
				v += -out * SUCK * -gust * k * delta
		elif suck > 0.0 and dist < reach and out.dot(fwd) > SUCK_CONE:
			# drawn in toward the mouth: the same push, reversed, a little lift so they flutter in
			var ks := BlowerFX.falloff(dist) * suck
			v += -out * PUSH * ks * delta
			if ks > 0.2:
				v.y += LIFT * 0.3 * ks * delta
				_air[i] = 1
			_yaw_v[i] += (_seed[i] - 0.5) * 30.0 * ks * delta
			# at the mouth they gather and ride along instead of shooting past the body
			if dist < Robot.RADIUS + 0.12:
				var inward := -v.dot(out)
				if inward > 0.0:
					v += out * inward
				v = Vector3(lerpf(v.x, rv.x, 0.3), v.y, lerpf(v.z, rv.z, 0.3))
		# the robot's body nudges leaves aside (they slide off its bumper)
		var body := Robot.RADIUS + _size[i] * 0.3
		if dist < body:
			p += out * (body - dist)
			v += out * 0.3 + rv * 0.4
		# the drain draws in leaves near it, resting ones too: a gentle pull to its centre plus a swirl
		var caught := false
		if drain_pos != Vector3.INF and p.y < 0.1:
			var dd := Vector3(drain_pos.x - p.x, 0, drain_pos.z - p.z)
			var dl := dd.length()
			if dl < CATCH_R:
				caught = true
				var dn := dd / maxf(dl, 0.001)
				var pull := CATCH_PULL * (1.0 - 0.6 * dl / CATCH_R)
				v += (dn + dn.cross(Vector3.UP) * 0.7) * pull * delta
		# settle back: a leaf resting by the border (or in a corner) slides softly back into the bed
		var edged := false
		if _air[i] == 0:
			var push := Vector3.ZERO
			var dl := p.x - _bounds.position.x
			var dr := _bounds.end.x - p.x
			var dt := p.z - _bounds.position.y
			var db := _bounds.end.y - p.z
			if dl < EDGE: push.x += 1.0 - dl / EDGE
			if dr < EDGE: push.x -= 1.0 - dr / EDGE
			if dt < EDGE: push.z += 1.0 - dt / EDGE
			if db < EDGE: push.z -= 1.0 - db / EDGE
			if push != Vector3.ZERO:
				edged = true
				v += push * EDGE_PULL * delta
		var moving := v.length() > 0.004 or _air[i] == 1 or caught or edged
		if not moving:
			_vel[i] = Vector3.ZERO
			continue
		dirty = true
		var floor_y := _rest_y(p)
		if _air[i] == 1:
			# flying: drag, a capped fall and a side sway like a falling leaf (more sway when falling)
			var damp := exp(-AIR_DRAG * delta)
			v.x *= damp
			v.z *= damp
			v.y = maxf(v.y - GRAVITY * delta, -FALL_MAX)
			var fall := clampf(-v.y / FALL_MAX, 0.0, 1.0)
			var t := Time.get_ticks_msec() * 0.001
			v.x += sin(t * 7.0 + _seed[i] * 40.0) * 1.6 * fall * delta
			v.z += cos(t * 6.0 + _seed[i] * 25.0) * 1.6 * fall * delta
			_flip_v[i] *= exp(-1.5 * delta)
		else:
			# sliding on the grass: friction, settles flat
			var f := exp(-GROUND_FRICTION * delta)
			v.x *= f
			v.z *= f
			v.y = 0.0
			_flip_v[i] *= exp(-10.0 * delta)
		var np := p + v * delta
		# walls stop them: bounce back softly
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(p.x, maxf(p.y, 0.03), p.z), Vector3(np.x, maxf(np.y, 0.03), np.z) + Vector3(v.x, 0, v.z).normalized() * 0.02,
			1, [_robot.get_rid()]))
		if not hit.is_empty():
			var n: Vector3 = hit.normal
			n.y = 0.0
			n = n.normalized()
			var vn := v.dot(n)
			if vn < 0.0:
				v -= n * vn * 1.4
			v.x *= 0.5
			v.z *= 0.5
			np = p
		# invisible borders: leaves stay in their bed (never blown into the house or the lawn), a soft bounce
		var inset := _size[i] * 0.5
		var lo := Vector2(_bounds.position.x + inset, _bounds.position.y + inset)
		var hi := Vector2(_bounds.end.x - inset, _bounds.end.y - inset)
		if np.x < lo.x or np.x > hi.x:
			np.x = clampf(np.x, lo.x, hi.x)
			# deflect along the border, away from the nearest corner: a leaf blown into a corner slides out
			v.z += signf(_bounds.get_center().y - np.z) * absf(v.x) * 0.85  # (with the 0.45 rebound: a little energy lost per hit)
			v.x = -v.x * 0.45  # the wind bounces off the border too: they rebound, never stay pinned
			_yaw_v[i] += v.z * 20.0
		if np.z < lo.y or np.z > hi.y:
			np.z = clampf(np.z, lo.y, hi.y)
			v.x += signf(_bounds.get_center().x - np.x) * absf(v.z) * 0.85
			v.z = -v.z * 0.45
			_yaw_v[i] += v.x * 20.0
		floor_y = _rest_y(np)
		if np.y <= floor_y and (v.y <= 0.0 or _air[i] == 0):
			np.y = floor_y
			if _air[i] == 1:
				_air[i] = 0
				v.y = 0.0
		_pos[i] = np
		_vel[i] = v
		_yaw_v[i] *= exp(-3.0 * delta)
		_yaw[i] += _yaw_v[i] * delta
		_flip[i] += _flip_v[i] * delta
		if _air[i] == 0:
			# land on a face: ease the tumble to the nearest flat side
			var flat := roundf(_flip[i] / PI) * PI
			_flip[i] = lerpf(_flip[i], flat, 1.0 - exp(-8.0 * delta))
		# the drain: a leaf low over the grate goes in
		if drain_pos != Vector3.INF and np.y < 0.06 \
				and Vector2(np.x - drain_pos.x, np.z - drain_pos.z).length() < DRAIN_R * 0.55:
			_gone[i] = 0.0
			collected += 1
			_gulp = 1.0
			continue
		_write(i, 1.0)
	# the grate's gulp: a quick dip and spring back (squash and stretch)
	if _drain and _gulp > 0.0:
		_gulp = maxf(_gulp - delta * 2.5, 0.0)
		var g := sin(_gulp * PI * 2.0) * _gulp * 0.12
		_drain.scale = Vector3(1.0 + g, 1.0 - g * 2.0, 1.0 + g)
	if dirty:
		multimesh.buffer = _buf


## Where a leaf lies at p: on top of the grass blades (taller grass holds it higher).
func _rest_y(p: Vector3) -> float:
	for patch: FloorPatch in _patches:
		if patch.contains(p):
			return 0.006 + patch.grass_height(p) * GRASS_TOP
	return 0.006


## Into the drain: spirals in to the centre, a tiny pop (anticipation), then shrinks and sinks with a
## last spin (Disney: anticipation, then the action, follow-through).
func _sink(i: int, delta: float) -> void:
	var u := clampf(_gone[i] / 0.55, 0.0, 1.0)
	var off := Vector2(_pos[i].x - drain_pos.x, _pos[i].z - drain_pos.z).rotated(10.0 * delta) * exp(-7.0 * delta)
	_pos[i] = Vector3(drain_pos.x + off.x, lerpf(_pos[i].y, -0.03, u * u), drain_pos.z + off.y)
	_yaw[i] += 14.0 * delta
	var k := 1.0 + 0.2 * sin(u / 0.25 * PI) if u < 0.25 else pow(1.0 - (u - 0.25) / 0.75, 1.6)
	if u >= 1.0:
		_gone[i] = 99.0
		_write(i, 0.0001)
		_pos[i] = Vector3(0, -50, 0)
		return
	_write(i, maxf(k, 0.0001))


func _write(i: int, k: float) -> void:
	var s := _size[i] * k
	# quad in XY, normal +Z: laid flat (normal up, leaf tip along -Z), tumbled around its long axis,
	# then turned by yaw
	var b := Basis(Vector3.UP, _yaw[i]) * Basis(Vector3.FORWARD, _flip[i]) * Basis(Vector3.RIGHT, -PI * 0.5)
	if _air[i] == 1:
		b = b * Basis(Vector3.RIGHT, sin(_flip[i] * 0.7 + _seed[i] * 9.0) * 0.6)  # flutter tilt
	b = b.scaled(Vector3(s, s, s))
	var o := _pos[i]
	var j := i * STRIDE
	_buf[j] = b.x.x; _buf[j + 1] = b.y.x; _buf[j + 2] = b.z.x; _buf[j + 3] = o.x
	_buf[j + 4] = b.x.y; _buf[j + 5] = b.y.y; _buf[j + 6] = b.z.y; _buf[j + 7] = o.y
	_buf[j + 8] = b.x.z; _buf[j + 9] = b.y.z; _buf[j + 10] = b.z.z; _buf[j + 11] = o.z


## A round grate set into the ground: dark slotted disc, metal rim (on a lawn, the grass under it is cut).
func _build_drain(lawn: FloorPatch) -> void:
	_drain = Node3D.new()
	_drain.name = "Drain"
	add_child(_drain)
	_drain.global_position = drain_pos + Vector3(0, 0.003, 0)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = DRAIN_R
	cyl.bottom_radius = DRAIN_R
	cyl.height = 0.006
	cyl.radial_segments = 40
	disc.mesh = cyl
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/drain_grate.gdshader")
	mat.set_shader_parameter(&"radius_m", DRAIN_R)
	disc.material_override = mat
	_drain.add_child(disc)
	# no grass growing through the grate (mask A = 0 under it, a little around; only on a lawn)
	if not lawn.grass:
		return
	var img := lawn._img
	var tpm := lawn.texels_per_m
	var c := lawn._to_px(drain_pos)
	var r := int(ceil((DRAIN_R + 0.03) * tpm))
	for y in range(maxi(c.y - r, 0), mini(c.y + r + 1, lawn._res.y)):
		for x in range(maxi(c.x - r, 0), mini(c.x + r + 1, lawn._res.x)):
			if Vector2(x - c.x, y - c.y).length() <= r:
				var px := img.get_pixel(x, y)
				px.a = 0.0
				img.set_pixel(x, y, px)
	lawn._dirty_tex = true
