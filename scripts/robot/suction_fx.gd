class_name SuctionFX
extends Node3D
## Aspirar VFX (Água + SQUARE), human: a soft smoky SWIRL on the floor around the robot, turning
## inward within the suction radius (air_swirl.gdshader, swirl = +1; the blower reuses it with -1).
## The pull strength is a spring: a tiny puff out first (anticipation), an overshoot, then it settles;
## on release it eases out. It greys a little while it is really carrying dust (the lifted spots from
## FloorPatch.suck), and the dust under it dissolves in soft round speckles (the suck stamps).
##   feed(robot, active, lifted_points, delta) each physics step (Robot).

const SHADER := preload("res://assets/shaders/air_swirl.gdshader")
const K := 150.0
const C := 11.0

var _k := 0.0
var _kv := 0.0
var _on := false
var _dust := 0.0
var _mesh: MeshInstance3D
var _mat: ShaderMaterial


func _ready() -> void:
	top_level = true
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"swirl", 1.0)
	_mat.set_shader_parameter(&"inner", Robot.RADIUS * 0.85 / Robot.SUCTION_R)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * Robot.SUCTION_R * 2.0
	_mesh = MeshInstance3D.new()
	_mesh.mesh = quad
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.visible = false
	add_child(_mesh)


## 0..1: how hard it is pulling now (the dust lifting follows it).
func amount() -> float:
	return clampf(_k, 0.0, 1.0)


## True while the swirl is on screen (tests).
func showing() -> bool:
	return _mesh.visible


func feed(robot: Node3D, active: bool, lifted: PackedVector3Array, delta: float) -> void:
	if active and not _on:
		_kv = -2.0  # a tiny puff out before the pull (anticipation)
	_on = active
	_kv += (K * ((1.0 if active else 0.0) - _k) - C * _kv) * delta
	_k = clampf(_k + _kv * delta, -0.2, 1.3)
	_dust = lerpf(_dust, clampf(float(lifted.size()) / 6.0, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	var vis := absf(_k) > 0.01 or active
	if vis and not _mesh.visible:
		_mesh.global_position = _floor_at(robot.global_position)
		_mesh.reset_physics_interpolation()
	_mesh.visible = vis
	if not vis:
		return
	_mesh.global_position = _floor_at(robot.global_position)
	# it grows in from a bit smaller as it spins up (squash-ish), the overshoot shows as a swell
	var s := lerpf(0.7, 1.0, clampf(_k, 0.0, 1.2))
	_mesh.scale = Vector3(s, 1.0, s)
	_mat.set_shader_parameter(&"fade", clampf(_k, 0.0, 1.2))
	_mat.set_shader_parameter(&"dust", _dust)


## The floor-FX rule: a hair above the walkable surface (a rug's top where one is).
func _floor_at(p: Vector3) -> Vector3:
	return Vector3(p.x, Rug.surface_y_at(get_tree(), p) + 0.004, p.z)
