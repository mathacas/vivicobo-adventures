class_name SoapBubbles
extends MultiMeshInstance3D
## Detergent foam, rebuilt (human: "refaz do zero"; the old 3D half-spheres were huge on the first frame
## and the tiny ones shimmered, being smaller than a pixel). Now: ONE MultiMesh of camera-facing quads,
## each drawn by soap_bubble.gdshader as an anti-aliased soap ring (fwidth edges, so it never flickers
## at any size). Unused instances are parked at zero scale far below the floor.
##
## Life of a bubble: dropped under the robot while it moves with the mop on detergent (the robot drives
## off it, so it appears in the wet trail), swells in with an overshoot, sits and wobbles, and pops at a
## random moment (quick stretch + fade). A slot is reused only after its bubble popped; if none is free,
## no bubble is spawned (human: "só reposiciona uma bolha depois dela estourar").
##   feed(pos, active, speed_k, delta)   speed_k 0..1 = robot speed / max

const MAX := 90
const RATE := 40.0            # bubbles per second while moving
const SPREAD := 0.13          # m around the robot centre (radius 0.17: under the body)
const SIZE_MIN := 0.022       # m across: never sub-pixel at the game zooms
const SIZE_MAX := 0.05
const LIFE_MIN := 0.6
const LIFE_MAX := 1.8
const SWELL := 0.35           # s: grows from a speck, fading in from 0 (human)
const POP := 0.06             # s: then "tum", gone
var PARK := Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), Vector3(0, -50, 0))  # parked slot (not a const: Basis.from_scale is not constant)

var _pos: PackedVector3Array = PackedVector3Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()   # 0 = free slot
var _age: PackedFloat32Array = PackedFloat32Array()
var _seed: PackedFloat32Array = PackedFloat32Array()
var _acc := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = MAX
	multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/soap_bubble.gdshader")
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pos.resize(MAX)
	_size.resize(MAX)
	_life.resize(MAX)
	_age.resize(MAX)
	_seed.resize(MAX)
	for i in MAX:
		_life[i] = 0.0
		mm.set_instance_transform(i, PARK)
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))


func feed(pos: Vector3, active: bool, speed_k: float, delta: float) -> void:
	# keep the culling box around the robot (instances live near it)
	custom_aabb = AABB(pos - Vector3(2, 0.5, 2), Vector3(4, 1, 4))
	if active and speed_k > 0.08:
		_acc += RATE * (0.5 + 0.5 * speed_k) * delta
		while _acc >= 1.0:
			_acc -= 1.0
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * SPREAD
			_spawn(pos + Vector3(cos(a) * r, 0.0, sin(a) * r))
	else:
		_acc = 0.0
	var mm := multimesh
	for i in MAX:
		if _life[i] <= 0.0:
			continue
		_age[i] += delta
		var age := _age[i]
		var life := _life[i]
		if age >= life:
			_life[i] = 0.0
			mm.set_instance_transform(i, PARK)
			continue
		var k := 1.0
		var pop := 0.0
		var fade_in := 1.0
		if age < SWELL:
			# grow from a speck with a small overshoot (ease-out back), opacity 0 -> 1
			var t := age / SWELL
			var u := t - 1.0
			k = maxf(1.0 + 2.2 * u * u * u + 1.2 * u * u, 0.05)
			fade_in = t * t * (3.0 - 2.0 * t)
		elif age > life - POP:
			pop = (age - (life - POP)) / POP
			k = 1.0 + pop * 0.45  # stretch as it bursts
		else:
			k = 1.0 + sin(age * 8.0 + _seed[i] * 20.0) * 0.04  # a soft wobble
		var s := _size[i] * maxf(k, 0.0)
		# the quad's centre sits half a bubble above the floor (a dome resting on it)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), _pos[i] + Vector3(0, s * 0.42, 0)))
		mm.set_instance_custom_data(i, Color(pop, _seed[i], fade_in, 0))


func _spawn(p: Vector3) -> void:
	var i := -1
	for j in MAX:
		if _life[j] <= 0.0:
			i = j
			break
	if i < 0:
		return  # every bubble still alive: never yank one away
	_pos[i] = Vector3(p.x, Rug.surface_y_at(get_tree(), p), p.z)  # the floor-FX rule (on a rug: its top)
	_size[i] = lerpf(SIZE_MIN, SIZE_MAX, pow(_rng.randf(), 1.8))  # many small, a few bigger
	_life[i] = _rng.randf_range(LIFE_MIN, LIFE_MAX)
	_age[i] = 0.0
	_seed[i] = _rng.randf()
