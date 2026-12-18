class_name RobotTrail
extends MeshInstance3D
## Speed trail while the robot runs: a soft ribbon a bit narrower than the robot, low over the
## floor, following its path and fading out over `life` seconds (assets/shaders/run_trail.gdshader).
## It eases in when the run starts and the tail finishes fading after the run ends.

@export var life := 0.32  # ~70% of the original 0.45
@export var width := 0.34  # visible ~0.3 m: a bit narrower than the robot (0.34 m)
@export var height := 0.05

var _pts: Array = []  # [position, time]
var _t := 0.0
var _mesh := ImmediateMesh.new()
var _strength := 0.0
var _tint := Color("#7a55ee")


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/run_trail.gdshader")
	material_override = mat
	set_tint(_tint)


## Call every physics step with the robot's position and whether it is running.
## `lift` = the visual body's height above the ground (hop, rug), so the ribbon rises and falls with it.
func feed(pos: Vector3, running: bool, delta: float, lift := 0.0) -> void:
	_t += delta
	_strength = move_toward(_strength, 1.0 if running else 0.0, delta * (6.0 if running else 3.0))
	if _strength > 0.0:
		var p := Vector3(pos.x, height + lift, pos.z)
		if _pts.is_empty() or (_pts[0][0] as Vector3).distance_to(p) > 0.02:
			_pts.push_front([p, _t])
	while not _pts.is_empty() and _t - (_pts[-1][1] as float) > life:
		_pts.pop_back()
	_rebuild()


func _rebuild() -> void:
	global_transform = Transform3D.IDENTITY
	_mesh.clear_surfaces()
	if _pts.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _pts.size():
		var p: Vector3 = _pts[i][0]
		var q: Vector3 = _pts[maxi(i - 1, 0)][0] if i > 0 else p
		var nxt: Vector3 = _pts[mini(i + 1, _pts.size() - 1)][0]
		var dir := (q - nxt)
		dir.y = 0.0
		if dir.length() < 1e-4:
			dir = Vector3.FORWARD
		var side := dir.normalized().cross(Vector3.UP)
		var age := clampf((_t - (_pts[i][1] as float)) / life, 0.0, 1.0)
		var w := width * 0.5 * lerpf(1.0, 0.6, age * age)  # full width at the robot, tapers late
		_mesh.surface_set_color(Color(1, 1, 1, _strength))
		_mesh.surface_set_uv(Vector2(age, 0.0))
		_mesh.surface_add_vertex(p + side * w)
		_mesh.surface_set_color(Color(1, 1, 1, _strength))
		_mesh.surface_set_uv(Vector2(age, 1.0))
		_mesh.surface_add_vertex(p - side * w)
	_mesh.surface_end()


## The ribbon wears the skin's body colour (Robot.set_skin calls this).
func set_tint(c: Color) -> void:
	_tint = c
	if material_override != null:
		(material_override as ShaderMaterial).set_shader_parameter(&"tint", c)


func tint() -> Color:
	return _tint


## 1 in the light, lower in the dark (RobotLights eases it): the unshaded streak dims with the room.
func set_light(k: float) -> void:
	if material_override is ShaderMaterial:
		(material_override as ShaderMaterial).set_shader_parameter(&"light_mul", k)
