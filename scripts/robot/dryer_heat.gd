class_name DryerHeat
extends Node3D
## Secador heat look (human: you have to FEEL it): one warm amber OmniLight under the robot (shadows
## off) with a gentle flicker that warms whatever it sits on (floor or rug; no decal plane: a plane on a
## rug looked "over and under at the same time", human). It fades in with an anticipation dip and a
## little overshoot and eases out. RobotModel.set_vent_heat (when the model has it) gets the very same
## value as the light, so the vents light up and cool down with it.
## Self-driven every physics frame from the parent Robot's `drying` (human: the vents once stayed lit
## forever): whatever stopped the drying (tool switch, wheel, button up, off the rug, a hop, no tank), the
## heat decays every frame it is not drying.

const K := 90.0
const C := 9.0
const LIGHT_E := 0.4  ## low (human): the glow must not wash out the wet/dry edge on the rug while drying

var _k := 0.0
var _kv := 0.0
var _on := false
var _vent := 0.0
var _light: OmniLight3D
var _t := 0.0
var _steam: CPUParticles3D  ## wisps from the wet spots being dried (human): more on wetter spots
var _wet_k := 0.0


func _ready() -> void:
	top_level = true
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = Robot.RADIUS * 3.2
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = false
	_light.light_specular = 0.15  # no hot sheen on the wet fibres: a warm tint, not a bright patch
	_light.light_energy = 0.0
	_light.visible = false
	add_child(_light)
	_steam = _make_steam()
	add_child(_steam)


## Vent heat now, 0..1 (tests).
func vent() -> float:
	return _vent


func _physics_process(delta: float) -> void:
	var robot := get_parent() as Node3D
	if robot == null:
		return
	var active: bool = robot.get(&"drying") == true and robot.get(&"product") == &"secador" \
			and robot.get(&"wheel_open") != true and robot.visible
	if active and not _on:
		_kv = -1.5  # a tiny dip before it warms (anticipation)
	_on = active
	_kv += (K * ((1.0 if active else 0.0) - _k) - C * _kv) * delta
	_k = clampf(_k + _kv * delta, -0.2, 1.3)
	_vent = clampf(_k, 0.0, 1.0)  # the vents follow the glow light exactly (human): same curve, same timing
	var model: Node = robot.get(&"_model")
	if model and model.has_method(&"set_vent_heat"):
		var v := _vent
		model.call(&"set_vent_heat", v)
	var k := clampf(_k, 0.0, 1.2)
	_update_steam(robot, k, delta)
	_light.visible = k > 0.01
	if not _light.visible:
		return
	_t += delta
	var pos := robot.global_position
	var dry_r: float = robot.get(&"_dry_r") if robot.get(&"_dry_r") != null else Robot.RADIUS
	# the warm pool grows with the drying radius
	_light.omni_range = maxf(dry_r * 1.6, Robot.RADIUS * 2.2)
	_light.global_position = Vector3(pos.x, Rug.surface_y_at(get_tree(), pos) + 0.06, pos.z)
	_light.light_energy = LIGHT_E * k * (0.9 + 0.1 * sin(_t * 11.0) * sin(_t * 6.7))


## Steam: a few soft wisps rising off the wet floor / rug in the dryer's reach, more where it is wetter,
## gone as it dries. Cheap: one CPUParticles3D, its rate from 5 wetness samples per physics frame.
func _make_steam() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 28
	p.lifetime = 1.3
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_height = 0.0
	p.emission_ring_radius = Robot.RADIUS * 1.6
	p.emission_ring_inner_radius = Robot.RADIUS * 0.9
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.05, 0)
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.16
	p.damping_min = 0.05
	p.damping_max = 0.1
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var sc := Curve.new()  # grows in, swells, thins out (ease)
	sc.add_point(Vector2(0.0, 0.25))
	sc.add_point(Vector2(0.35, 0.9))
	sc.add_point(Vector2(1.0, 1.4))
	p.scale_amount_curve = sc
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.25, Color(1, 0.98, 0.96, 0.22))
	grad.add_point(0.6, Color(1, 1, 1, 0.12))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _wisp_tex()
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	return p


static var _wisp: GradientTexture2D
static func _wisp_tex() -> GradientTexture2D:
	if _wisp == null:
		_wisp = GradientTexture2D.new()
		_wisp.fill = GradientTexture2D.FILL_RADIAL
		_wisp.fill_from = Vector2(0.5, 0.5)
		_wisp.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_wisp.gradient = g
		_wisp.width = 32
		_wisp.height = 32
	return _wisp


func _update_steam(robot: Node3D, k: float, delta: float) -> void:
	var wet := 0.0
	if k > 0.3:
		var pos := robot.global_position
		var r := Robot.RADIUS * 1.2
		for i in 5:
			var q := pos + (Vector3(cos(i * 1.2566), 0, sin(i * 1.2566)) * r if i < 4 else Vector3.ZERO)
			wet = maxf(wet, _wet_at(q))
	_wet_k = lerpf(_wet_k, wet * clampf(k, 0.0, 1.0), 1.0 - exp(-4.0 * delta))  # eased in and out
	_steam.emitting = _wet_k > 0.05
	_steam.color = Color(1, 1, 1, clampf(_wet_k * 1.3, 0.0, 1.0))  # wetter = denser wisps (the ramp is multiplied by it)
	if _steam.emitting:
		var pos := robot.global_position
		_steam.global_position = Vector3(pos.x, Rug.surface_y_at(get_tree(), pos) + 0.015, pos.z)


func _wet_at(q: Vector3) -> float:
	var rug := Rug.at(get_tree(), q)
	if rug:
		return clampf(rug.soak_at(q) * 1.4, 0.0, 1.0)
	for patch: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if patch.contains(q):
			return clampf(patch.sample(q).z * 1.2, 0.0, 1.0)
	return 0.0
