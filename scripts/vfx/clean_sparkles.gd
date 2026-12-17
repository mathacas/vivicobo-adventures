class_name CleanSparkles
extends MultiMeshInstance3D
## A burst of star sparkles over a floor patch that just became 100% clean (FloorPatch._complete).
## Each star follows the shine sweep (diagonal delay), pops in past full size and settles
## (Disney: overshoot), twinkles, spins a little and shrinks away. Frees itself when done.
##
## Instance data is written as a whole `multimesh.buffer`, never with set_instance_*: those only
## reach the GPU a frame later, so the first frame drew the fresh buffer's uninitialized memory
## (probe: instance scales of 55..404 m) -> giant additive stars flashed as a patch completed (human).

const STRIDE := 20  # TRANSFORM_3D (12) + color (4) + custom data (4) floats per instance

@export var count := 40
@export var star_size := 0.04  # small twinkles (human: "estrelinhas gigantes")
@export var sweep_time := 1.1  # = floor_clean.gdshader shine_duration
var area := Vector2(2.0, 2.0)
## The patch material: its shine_t (sweep progress) follows this node's clock.
var floor_mat: ShaderMaterial

var _t := 0.0
var _stars: Array = []  # [local pos, delay, life, size, spin speed]
var _buf := PackedFloat32Array()


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = count
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/sparkle.gdshader")
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-area.x, 0, -area.y) * 0.5, Vector3(area.x, 0.6, area.y))
	for i in count:
		var u := randf()
		var v := randf()
		var pos := Vector3((u - 0.5) * area.x * 0.95, randf_range(0.02, 0.22), (v - 0.5) * area.y * 0.95)
		var delay := _sweep_pos(pos) * sweep_time * 0.85 + randf_range(-0.05, 0.1)
		_stars.append([pos, maxf(delay, 0.0), randf_range(0.45, 0.75), star_size * randf_range(0.6, 1.3), randf_range(-3.0, 3.0)])
	# every instance hidden (tiny, black, no spin) in the very first buffer the GPU sees
	_buf.resize(count * STRIDE)
	_buf.fill(0.0)
	for i in count:
		_put(i, _stars[i][0], 1e-4, 0.0, 0.0)  # already at its spot, opacity 0, minimum scale
	mm.buffer = _buf
	multimesh = mm


func _process(delta: float) -> void:
	_t += delta
	if floor_mat:
		floor_mat.set_shader_parameter(&"shine_t", _t / sweep_time if _t < sweep_time else -1.0)
	var alive := false
	for i in _stars.size():
		var s: Array = _stars[i]
		var k := (_t - (s[1] as float)) / (s[2] as float)
		var sc := 0.0
		var b := 0.0
		if k > 0.0 and k < 1.0:
			alive = true
			# pop: quick rise past 1, settle, then ease out to nothing
			sc = _pop(k)
			b = 1.0 - k * k
			b *= 0.75 + 0.25 * sin(_t * 30.0 + i)  # twinkle
		elif k <= 0.0:
			alive = true
		var pos: Vector3 = s[0] + Vector3(0, maxf(k, 0.0) * 0.06, 0)
		_put(i, pos, (s[3] as float) * sc + 1e-4, b, (s[4] as float) * _t)
	multimesh.buffer = _buf
	if not alive:
		queue_free()


## One instance into _buf: uniform scale `sc` at `pos`, white with brightness `b`, spin angle `spin`.
func _put(i: int, pos: Vector3, sc: float, b: float, spin: float) -> void:
	var o := i * STRIDE
	_buf[o] = sc; _buf[o + 1] = 0.0; _buf[o + 2] = 0.0; _buf[o + 3] = pos.x
	_buf[o + 4] = 0.0; _buf[o + 5] = sc; _buf[o + 6] = 0.0; _buf[o + 7] = pos.y
	_buf[o + 8] = 0.0; _buf[o + 9] = 0.0; _buf[o + 10] = sc; _buf[o + 11] = pos.z
	_buf[o + 12] = 1.0; _buf[o + 13] = 1.0; _buf[o + 14] = 1.0; _buf[o + 15] = b
	_buf[o + 16] = spin; _buf[o + 17] = 0.0; _buf[o + 18] = 0.0; _buf[o + 19] = 0.0


## 0..1 position along the shine sweep (screen bottom-left -> top-right), like floor_clean.gdshader.
func _sweep_pos(local: Vector3) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0.5
	var b := cam.global_basis
	var d := Vector2(b.x.x - b.z.x, b.x.z - b.z.z).normalized()
	return clampf(Vector2(local.x, local.z).dot(d) / area.length() + 0.5, 0.0, 1.0)


static func _pop(k: float) -> float:
	if k < 0.18:
		var a := k / 0.18
		return 1.25 * (1.0 - (1.0 - a) * (1.0 - a))  # ease out up to 1.25
	if k < 0.32:
		return lerpf(1.25, 1.0, (k - 0.18) / 0.14)   # settle
	var o := (k - 0.32) / 0.68
	return 1.0 - o * o                              # ease in away
