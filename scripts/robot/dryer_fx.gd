class_name DryerFX
extends Node3D
## Secador strength spring (the air cone it drew is off: human, the drying shows on the floor). Was: a cone of warm shimmering air (dryer_air.gdshader) blowing from the robot's nose down
## onto the floor ahead. Springs out when it starts (a quick suck-in first: anticipation, then
## overshoot and settle), breathes while on, shrinks back on release.
##   feed(active, delta) each physics step (Robot).

const LEN := 0.38          ## m, cone length
const NOZZLE_R := 0.025
const FAR_R := 0.16
const TILT := 0.3          ## rad down toward the floor
const K := 180.0
const C := 13.0

var _k := 0.0
var _kv := 0.0
var _on := false
var _t := 0.0
var _cone: MeshInstance3D
var _mat: ShaderMaterial


func _ready() -> void:
	var m := CylinderMesh.new()
	m.top_radius = FAR_R       # UV.y = 0 here (far end)
	m.bottom_radius = NOZZLE_R # UV.y = 1 at the nozzle
	m.height = LEN
	m.radial_segments = 24
	m.rings = 6
	m.cap_top = false
	m.cap_bottom = false
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/shaders/dryer_air.gdshader")
	_cone = MeshInstance3D.new()
	_cone.name = "AirCone"
	_cone.mesh = m
	_cone.material_override = _mat
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cone)
	visible = false


## 0..1: how hard it is blowing now (drying strength follows it).
func amount() -> float:
	return clampf(_k, 0.0, 1.0)


func feed(active: bool, delta: float) -> void:
	if active and not _on:
		_kv = -2.5  # a little suck-in before it blows (anticipation)
	_on = active
	_t += delta
	_kv += (K * ((1.0 if active else 0.0) - _k) - C * _kv) * delta
	_k = clampf(_k + _kv * delta, -0.2, 1.3)
	visible = false  # no air cone (human): the drying shows on the floor itself; the spring still sets amount()
	if not visible:
		return
	var breathe := 1.0 + 0.04 * sin(_t * 9.0) + 0.025 * sin(_t * 23.0)
	var len_k := maxf(_k, 0.02)
	var w := clampf(_k, 0.05, 1.3) * breathe
	# the cone's +Y points forward and a little down; its nozzle sits at the robot's nose
	var dir := Vector3(0, -sin(TILT), -cos(TILT))
	var nozzle := Vector3(0, 0.06, -Robot.RADIUS * 0.9)
	_cone.basis = Basis(Vector3.RIGHT, -PI * 0.5 - TILT) * Basis.from_scale(Vector3(w, len_k, w))
	_cone.position = nozzle + dir * LEN * 0.5 * len_k
	_mat.set_shader_parameter(&"fade", clampf(_k, 0.0, 1.0))
