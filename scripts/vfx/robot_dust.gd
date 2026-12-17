class_name RobotDust
extends Node3D
## Soft toon dust puffs for the robot (ported from Vivicos Tennis ChibiDust, with the human's ok):
## a burst when it starts to run, a light trail kicked out behind it while it runs. ONE MultiMesh
## pool of camera-facing puffs (assets/shaders/dust_puff.gdshader), world space; nothing alive =
## hidden. Motion is eased (fast out, heavy drag), puffs grow then dissolve (follow-through).

const PUFF_SHADER := preload("res://assets/shaders/dust_puff.gdshader")

@export var max_puffs := 64
@export var trail_rate := 42.0          ## puffs per second while running
@export var puff_size := Vector2(0.02, 0.035)
@export var tint := Color(1.0, 0.97, 0.93, 0.55)

var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()
var _age: PackedFloat32Array = []
var _life: PackedFloat32Array = []
var _from: PackedVector3Array = []
var _dir: PackedVector3Array = []
var _up: PackedFloat32Array = []
var _size: PackedFloat32Array = []
var _roll: PackedFloat32Array = []
var _spin: PackedFloat32Array = []
var _seed: PackedFloat32Array = []
var _next := 0
var _trail_acc := 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = PUFF_SHADER
	quad.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = max_puffs
	_mm.visible_instance_count = 0
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)
	_age.resize(max_puffs)
	_life.resize(max_puffs)
	_up.resize(max_puffs)
	_size.resize(max_puffs)
	_roll.resize(max_puffs)
	_spin.resize(max_puffs)
	_seed.resize(max_puffs)
	_from.resize(max_puffs)
	_dir.resize(max_puffs)
	_age.fill(-1.0)
	visible = false


## Run start: a half ring of puffs kicked backwards from the robot's rear (anticipation of the dash).
func burst(pos: Vector3, back: Vector3, radius: float) -> void:
	var b := Vector3(back.x, 0.0, back.z).normalized()
	var side := b.cross(Vector3.UP)
	for j in 9:
		var a := lerpf(-1.3, 1.3, float(j) / 8.0) + _rng.randf_range(-0.15, 0.15)
		var d := (b * cos(a) + side * sin(a)).normalized()
		_spawn(pos + d * radius * 0.9, d * _rng.randf_range(0.12, 0.22) + b * 0.08, 1.2)


## While running: call every frame; emits puffs from the rear edge, pushed back and a bit sideways.
func trail(pos: Vector3, back: Vector3, radius: float, delta: float) -> void:
	_trail_acc += delta * trail_rate
	var b := Vector3(back.x, 0.0, back.z).normalized()
	var side := b.cross(Vector3.UP)
	while _trail_acc >= 1.0:
		_trail_acc -= 1.0
		var s := _rng.randf_range(-0.8, 0.8)
		_spawn(pos + b * radius * 0.85 + side * s * radius * 0.6, b * _rng.randf_range(0.06, 0.12) + side * s * 0.05, 0.8)


func _spawn(p: Vector3, d: Vector3, k: float) -> void:
	var i := _next
	_next = (_next + 1) % max_puffs
	_from[i] = p + Vector3.UP * 0.02
	_dir[i] = d
	_age[i] = 0.0
	_life[i] = _rng.randf_range(0.3, 0.5) * k
	_up[i] = _rng.randf_range(0.02, 0.06)
	_size[i] = _rng.randf_range(puff_size.x, puff_size.y) * k
	_roll[i] = _rng.randf() * TAU
	_spin[i] = _rng.randf_range(-1.5, 1.5)
	_seed[i] = _rng.randf()
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	global_transform = Transform3D.IDENTITY
	var alive := 0
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in max_puffs:
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		var t := _age[i] / _life[i]
		if t >= 1.0:
			_age[i] = -1.0
			continue
		var out := 1.0 - pow(1.0 - t, 3.0)
		var p := _from[i] + _dir[i] * out + Vector3.UP * _up[i] * sqrt(t)
		var s := _size[i] * lerpf(0.6, 2.2, 1.0 - pow(1.0 - t, 2.0)) * smoothstep(0.0, 0.08, t)
		_mm.set_instance_transform(alive, Transform3D(Basis.IDENTITY, p))
		_mm.set_instance_color(alive, Color(tint, tint.a * (1.0 - smoothstep(0.85, 1.0, t))))
		_mm.set_instance_custom_data(alive, Color(s, _roll[i] + _spin[i] * t, smoothstep(0.65, 1.0, t) * 0.6, _seed[i]))
		lo = lo.min(p - Vector3.ONE * s)
		hi = hi.max(p + Vector3.ONE * s)
		alive += 1
	_mm.visible_instance_count = alive
	if alive == 0:
		visible = false
		return
	_mmi.custom_aabb = AABB(lo, hi - lo)
