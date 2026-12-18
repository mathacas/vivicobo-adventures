class_name DockPad
extends Node3D
## The robot's base, redesigned (human, 18/12): no tall garage, just a low round pad in the robot's
## own colour, a black rubber circle in the middle where the robot parks, and an LED ring around it
## made of square pixels like the robot's visor (dock_led.gdshader). The ring is the charge meter:
##   idle      two LED "eyes" on the ring that look around and blink (the base is a little character)
##   charging  the robot is on it (Robot refill reach): the ring fills around with the tanks' level,
##             a bright head sweeping ahead of the fill
##   full      a happy flash: the eyes turn into "^ ^", the pad bounces, then it settles to idle
## Disney: the pad dips when the robot rolls on (anticipation), overshoots and settles; the full pop
## squashes and stretches.
##   DockPad.replace_all(level)  swaps every `water_station` node's old dock visuals and solids for a pad
##                               (the node, its group and position stay: refill, spawn and at_base work as before).
##   DockPad.attach(station)     the same for one station.

const PAD_R := 0.27          ## m: outer radius (robot 0.17 + a rim the eye reads as "the base")
const PAD_H := 0.012         ## m: thin, no collision: the robot just rolls on
const RUBBER_R := 0.19
const RING_IN := 0.203
const RING_OUT := 0.243
const REACH := 0.35          ## = Robot refill / at_base reach
const DEFAULT_COLOR := Color(0.55, 0.36, 0.86)
const FULL_T := 2.6         ## s: the "full" celebration (comets, blinks, happy eyes)

var _robot: Robot
var _ring_mat: ShaderMaterial
var _body_mat: StandardMaterial3D
var _vis: Node3D
var _on := false
var _charge := 0.0           ## shown fill (eased)
var _full_t := -1.0          ## seconds since the full pop (-1 = none)
var _dip := 0.0              ## spring offset for the pad's squash
var _dip_v := 0.0
var _was_full := false
var _look := 0.0             ## eased eye angle (the eyes glance, they do not snap)


static func replace_all(level: Node) -> void:
	for st: Node in level.get_tree().get_nodes_in_group(&"water_station"):
		if st is Node3D and st.get_node_or_null("DockPad") == null:
			attach(st)


static func attach(station: Node3D) -> DockPad:
	for c: Node in station.get_children():
		if c is Node3D:  # the old garage: model, solids, roof label
			station.remove_child(c)
			c.queue_free()
	var pad := DockPad.new()
	pad.name = "DockPad"
	station.add_child(pad)
	return pad


func _ready() -> void:
	_vis = Node3D.new()
	add_child(_vis)
	var col := DEFAULT_COLOR
	var r := get_tree().get_first_node_in_group(&"robot") as Robot
	if r and r.model():
		col = r.model().body.color  # the robot's current Cor 1
	# the pad: a bevelled disc in the robot's colour, soft plastic
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = col
	_body_mat.roughness = 0.35
	_body_mat.clearcoat_enabled = true
	_body_mat.clearcoat_roughness = 0.2
	var disc := CylinderMesh.new()
	disc.top_radius = PAD_R - 0.012
	disc.bottom_radius = PAD_R
	disc.height = PAD_H
	disc.radial_segments = 64
	disc.rings = 1
	_add_mesh(disc, _body_mat, Vector3(0, PAD_H * 0.5, 0))
	# black rubber circle, a hair above the pad top (matte)
	var rub := StandardMaterial3D.new()
	rub.albedo_color = Color(0.05, 0.05, 0.06)
	rub.roughness = 0.9
	var rd := CylinderMesh.new()
	rd.top_radius = RUBBER_R
	rd.bottom_radius = RUBBER_R
	rd.height = 0.002
	rd.radial_segments = 64
	_add_mesh(rd, rub, Vector3(0, PAD_H + 0.001, 0))
	# LED ring: a flat annulus quad drawn by the shader (pixels in polar cells)
	var q := PlaneMesh.new()
	q.size = Vector2(RING_OUT * 2.0, RING_OUT * 2.0)
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = preload("res://assets/shaders/dock_led.gdshader")
	_ring_mat.set_shader_parameter(&"r_in", RING_IN / RING_OUT * 0.5)
	_ring_mat.set_shader_parameter(&"r_out", 0.5)
	_add_mesh(q, _ring_mat, Vector3(0, PAD_H + 0.0015, 0))
	# a little light so the ring glows on the floor around it
	var omni := OmniLight3D.new()
	omni.light_color = Color(0.55, 0.95, 1.0)
	omni.light_energy = 0.25
	omni.omni_range = 0.6
	omni.shadow_enabled = false
	omni.position = Vector3(0, 0.05, 0)
	omni.name = "Glow"
	_vis.add_child(omni)


func _add_mesh(m: Mesh, mat: Material, p: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis.add_child(mi)


func _process(delta: float) -> void:
	_follow_robot_colour()
	if _robot == null or not is_instance_valid(_robot):
		_robot = get_tree().get_first_node_in_group(&"robot") as Robot
		if _robot == null:
			return
	var gp := global_position
	var rp := _robot.global_position
	var on := Vector2(rp.x - gp.x, rp.z - gp.z).length() < REACH
	if on and not _on:
		_dip_v -= 2.2  # the robot rolls on: the pad gives a little (anticipation)
	_on = on
	var level := _tank_level()
	_charge = lerpf(_charge, level if on else 0.0, 1.0 - exp(-6.0 * delta))
	var full := on and level >= 0.995
	if full and not _was_full:
		_full_t = 0.0
		_dip_v += 4.5  # pop: a happy hop of the pad
	_was_full = full
	if _full_t >= 0.0:
		_full_t += delta
		if _full_t > FULL_T:
			_full_t = -1.0
	# spring: overshoot and settle
	_dip_v += (-_dip * 160.0 - _dip_v * 9.0) * delta
	_dip += _dip_v * delta
	_vis.scale = Vector3(1.0 - _dip * 0.04, 1.0 + _dip * 0.35, 1.0 - _dip * 0.04)
	# eyes look toward the robot when it comes near (the base notices you)
	var to := Vector3(rp.x - gp.x, 0, rp.z - gp.z)
	var lt := global_basis.inverse() * to  # in pad space, measured like the shader: atan(x, -z) (human: the eyes looked the wrong way)
	var want := atan2(lt.x, -lt.z)
	# always follow the robot, at any distance (human)
	_look += wrapf(want - _look, -PI, PI) * (1.0 - exp(-3.0 * delta))  # a lazy glance that settles
	var look := _look
	_ring_mat.set_shader_parameter(&"mode", 2.0 if _full_t >= 0.0 else (1.0 if on else 0.0))
	_ring_mat.set_shader_parameter(&"charge", _charge)
	_ring_mat.set_shader_parameter(&"look_angle", look)
	_ring_mat.set_shader_parameter(&"near", clampf(1.5 - to.length(), 0.0, 1.0))
	_ring_mat.set_shader_parameter(&"pop", clampf(_full_t / FULL_T, 0.0, 1.0) if _full_t >= 0.0 else 0.0)
	(_vis.get_node("Glow") as OmniLight3D).light_energy = 0.2 + (0.5 if on else 0.0) + (_celebrate_glow() if _full_t >= 0.0 else 0.0)


## The robot's tanks, 0..1 (the base refills every tank: the lowest one decides "full").
func _tank_level() -> float:
	var lo := 1.0
	for k: StringName in _robot.tanks:
		lo = minf(lo, float(_robot.tanks[k]) / maxf(_robot.water_max, 0.001))
	return lo


## The glow follows the ring's show: bright while the comets race, pulsing with the blinks, then easing off.
func _celebrate_glow() -> float:
	var u := _full_t / FULL_T
	if u < 0.45:
		return 1.4
	if u < 0.7:
		return 1.6 if fmod((u - 0.45) / 0.25 * 2.0, 1.0) < 0.5 else 0.2
	return lerpf(0.9, 0.0, (u - 0.7) / 0.3)


## The pad follows the robot's Cor 1 live (human: change the robot's colour at the base, the base changes too).
func _follow_robot_colour() -> void:
	var r := _robot if _robot else get_tree().get_first_node_in_group(&"robot") as Robot
	if r and r.model() and _body_mat.albedo_color != r.model().body.color:
		_body_mat.albedo_color = r.model().body.color
