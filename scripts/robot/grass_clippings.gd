class_name GrassClippings
extends MultiMeshInstance3D
## Grass clippings thrown by the mower (human: "partículas de folhas voando em volta do robô conforme
## eu vou cortando"). ONE MultiMesh of small two-sided blade bits (grass_clipping.gdshader: two-tone,
## the lawn's colours). Pool (human): every bit exists from the start at opacity 0 and minimum scale;
## a bit is placed first, then fades in and grows (overshoot), so nothing ever pops in at full size.
##
## Bits spawn only where grass is really being cut: the robot samples the rim ahead of it BEFORE the
## cut, and a spot still taller than the cut height throws a bit with a chance that grows with its
## height (tall grass = a spray, short regrowth = a few). Life of a bit: thrown out and up from the
## rim (out + along the blade's turn), tumbling; air drag slows it, it flutters down swaying like a
## leaf, lands flat, rests a moment and fades away.
##   feed(pos, dir, active, delta)   dir = robot travel direction (xz), active = Robot.mowing
##
## Instance data goes in as a whole `multimesh.buffer` (see CleanSparkles: set_instance_* reaches
## the GPU a frame late, and the first frame would draw uninitialised instances).

const MAX := 160
const STRIDE := 16              # TRANSFORM_3D (12) + color (4)
const SAMPLES := 4              # rim spots tested per physics step
const RIM_MIN := 0.75           # x Robot.RADIUS: the band where the blade meets fresh grass
const RIM_MAX := 1.02
const CUT := 0.08               # = FloorPatch.GRASS_CUT
const LEN_MIN := 0.03           # m: blade bit length (readable at the game zooms)
const LEN_MAX := 0.055
const GROW := 0.09              # s: fade in + grow with an overshoot (after it is placed)
const REST_MIN := 0.15          # s lying on the floor before fading
const REST_MAX := 0.45
const FADE := 0.35              # s
const GRAVITY := 7.0
const DRAG := 3.2               # 1/s air drag (light bits: they lose the throw fast)
const FALL_MAX := 0.38          # m/s terminal fall: they flutter down, never drop like stones
## The lawn's tones (grass_blades.gdshader), a step darker: a lit bit in the sun reads lighter than a blade in the lawn.
const LIGHT := Color(0.34, 0.56, 0.14)
const MID := Color(0.17, 0.38, 0.07)
const DARK := Color(0.07, 0.2, 0.035)

var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _axis := PackedVector3Array()   # tumble axis
var _ang := PackedFloat32Array()
var _spin := PackedFloat32Array()   # rad/s
var _len := PackedFloat32Array()
var _age := PackedFloat32Array()
var _rest := PackedFloat32Array()   # time on the floor (-1 = flying)
var _rest_max := PackedFloat32Array()
var _seed := PackedFloat32Array()
var _col := PackedColorArray()
var _live := PackedByteArray()
var _buf := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _turn := 1.0                    # blade turn direction (sign)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = MAX
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/grass_clipping.gdshader")
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pos.resize(MAX); _vel.resize(MAX); _axis.resize(MAX); _ang.resize(MAX); _spin.resize(MAX)
	_len.resize(MAX); _age.resize(MAX); _rest.resize(MAX); _rest_max.resize(MAX); _seed.resize(MAX)
	_col.resize(MAX); _live.resize(MAX)
	_buf.resize(MAX * STRIDE)
	for i in MAX:
		_live[i] = 0
		_axis[i] = Vector3.UP
		_write(i, Basis.from_scale(Vector3.ONE * 1e-4), Vector3(0, -50, 0), Color(0, 0, 0, 0))
	mm.buffer = _buf
	multimesh = mm


func feed(pos: Vector3, dir: Vector3, active: bool, delta: float) -> void:
	custom_aabb = AABB(pos - Vector3(2, 0.5, 2), Vector3(4, 1.5, 4))
	if active:
		var fwd := Vector3(dir.x, 0, dir.z)
		var moving := fwd.length() > 0.05
		fwd = fwd.normalized() if moving else Vector3.FORWARD
		for s in SAMPLES:
			# ahead of the robot when it moves (that is where the uncut grass is), all round when not
			var a := _rng.randf_range(-1.7, 1.7) if moving else _rng.randf() * TAU
			var out := fwd.rotated(Vector3.UP, a)
			var p := pos + out * Robot.RADIUS * _rng.randf_range(RIM_MIN, RIM_MAX)
			var h := _height(p)
			if h > CUT + 0.03 and _rng.randf() < (h - CUT) * 0.6:
				_spawn(p, out, h)
	var any := false
	for i in MAX:
		if _live[i] == 0:
			continue
		any = true
		_step(i, delta)
	if any or active:
		multimesh.buffer = _buf


## Grass height under p (0 off grass), read before the robot cuts this step.
func _height(p: Vector3) -> float:
	for patch: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if patch.grass and patch.contains(p):
			return patch.grass_height(p)
	return 0.0


func _spawn(p: Vector3, out: Vector3, h: float) -> void:
	var i := _live.find(0)
	if i < 0:
		return  # every bit still in the air or resting: never yank one away
	_live[i] = 1
	_pos[i] = p + Vector3(0, 0.02 + h * 0.03, 0)
	# out from the rim plus along the blade's turn, and up; taller grass throws a bit higher
	var side := out.cross(Vector3.UP) * _turn
	var v := out * _rng.randf_range(0.5, 1.1) + side * _rng.randf_range(0.2, 0.7)
	_vel[i] = v + Vector3(0, _rng.randf_range(0.7, 1.2) + h * 0.4, 0)
	_axis[i] = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-1, 1)).normalized()
	_ang[i] = _rng.randf() * TAU
	_spin[i] = _rng.randf_range(9.0, 20.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
	_len[i] = lerpf(LEN_MIN, LEN_MAX, _rng.randf())
	_age[i] = 0.0
	_rest[i] = -1.0
	_rest_max[i] = _rng.randf_range(REST_MIN, REST_MAX)
	_seed[i] = _rng.randf()
	# taller grass gives darker tips; each bit a little different
	var c := MID.lerp(DARK, clampf(h, 0.0, 1.0) * _rng.randf()).lerp(LIGHT, _rng.randf() * 0.35)
	_col[i] = c.darkened(_rng.randf_range(0.0, 0.15))
	_turn = -_turn if _rng.randf() < 0.02 else _turn


func _step(i: int, delta: float) -> void:
	_age[i] += delta
	var age := _age[i]
	var p := _pos[i]
	var basis: Basis
	var alpha := 1.0
	if _rest[i] < 0.0:
		# flying: drag, gravity capped at a slow flutter, a leaf-like side sway while it falls
		var v := _vel[i] * exp(-DRAG * delta)
		v.y = maxf(v.y - GRAVITY * delta, -FALL_MAX)
		var sway := sin(age * 11.0 + _seed[i] * 30.0) * 0.35 * clampf(-v.y / FALL_MAX, 0.0, 1.0)
		v += Vector3(cos(_seed[i] * TAU), 0, sin(_seed[i] * TAU)) * sway * delta * 6.0
		_vel[i] = v
		p += v * delta
		# tumbling, slowing down as the throw dies (follow-through)
		_spin[i] *= exp(-1.2 * delta)
		_ang[i] += _spin[i] * delta
		basis = Basis(_axis[i], _ang[i])
		if p.y <= 0.004 and v.y < 0.0:
			p.y = 0.004
			_rest[i] = 0.0
	else:
		# landed: settles flat with a tiny bounce of its tilt, rests, then fades
		_rest[i] += delta
		var t := clampf(_rest[i] / 0.15, 0.0, 1.0)
		var flat := Basis(Vector3.RIGHT, -PI * 0.5).rotated(Vector3.UP, _seed[i] * TAU)
		var settle := Basis(Vector3.RIGHT, sin(t * PI) * 0.25 * (1.0 - t))
		basis = flat * settle
		if _rest[i] > _rest_max[i]:
			var f := (_rest[i] - _rest_max[i]) / FADE
			alpha = 1.0 - f * f
			if f >= 1.0:
				_live[i] = 0
				_write(i, Basis.from_scale(Vector3.ONE * 1e-4), Vector3(0, -50, 0), Color(0, 0, 0, 0))
				return
	_pos[i] = p
	# grow in from a speck with an overshoot (ease-out back), opacity 0 -> 1
	var k := 1.0
	if age < GROW:
		var t := age / GROW
		var u := t - 1.0
		k = maxf(1.0 + 2.4 * u * u * u + 1.4 * u * u, 0.02)
		alpha *= t * t * (3.0 - 2.0 * t)
	var l := _len[i] * k
	var c := _col[i]
	c.a = alpha
	_write(i, basis * Basis.from_scale(Vector3(l * 0.38, l, 1.0)), p, c)


func _write(i: int, b: Basis, o: Vector3, c: Color) -> void:
	var j := i * STRIDE
	_buf[j] = b.x.x; _buf[j + 1] = b.y.x; _buf[j + 2] = b.z.x; _buf[j + 3] = o.x
	_buf[j + 4] = b.x.y; _buf[j + 5] = b.y.y; _buf[j + 6] = b.z.y; _buf[j + 7] = o.y
	_buf[j + 8] = b.x.z; _buf[j + 9] = b.y.z; _buf[j + 10] = b.z.z; _buf[j + 11] = o.z
	_buf[j + 12] = c.r; _buf[j + 13] = c.g; _buf[j + 14] = c.b; _buf[j + 15] = c.a
