class_name RobotLights
extends Node3D
## The robot's own lights for dark places (human, 2026-12-18):
##   - visor glow: the face screen lights a SMALL patch just ahead. On whenever the place is dark.
##   - flashlight (lanterna): a spot reaching further ahead. Toggled by the player; spends battery (the
##     battery lives here: it drains while lit, refills at the base, and an empty battery switches the
##     lamp off with the "empty" cue. It STARTS weak (dimmer, shorter, narrower, a soft sagging flicker);
##     the Oficina upgrades (Economy flags on Robot.items) are "Lanterna melhor" (lanterna_plus: full
##     brightness and beam, no flicker) and "Bateria maior" (bateria_plus: lasts longer). HUD: battery_changed.
##   - LED skirt: a ring of light all around the base, like the dryer's halo. Bought; small radius.
## Every number is a live property: the Debug Kit window "Luzes do robô" (scripts/debug/robot_lights_window.gd) tunes them.
## Animation: lights come on with a quick flicker and a soft overshoot, and fade out eased (no hard pops).
##   set_dark(bool), toggle_flashlight(), set_flashlight(bool), set_led(bool), flashlight_on()

const GROUP := &"robot_lights"
const ROBOT_LAYER := 20  ## FloorMirror.MIRROR_LAYER: the robot's meshes are drawn on it (and not on layer 1)
const TUNING := "res://data/debug/robot_lights.cfg"  ## the debug window writes here live; loaded as the defaults
const WARM := Color(1.0, 0.93, 0.8)
const BATTERY_S := 45.0        ## s of light on a full battery (the starting one)
const BATTERY_PLUS_S := 120.0  ## s with "Bateria maior"
const RECHARGE_S := 4.0        ## s from empty to full at the base
const BASE_REACH := 0.35       ## m: at the base (Robot: same as the water station refill)
const WEAK_ENERGY := 0.55      ## the starting lamp, x the tuned flash_* numbers
const WEAK_RANGE := 0.6
const WEAK_ANGLE := 0.75
const SAG_EVERY := Vector2(2.5, 6.0)  ## s between the weak lamp's sags (much sooner on a low battery)
const LOW := 0.2               ## battery share below which the lamp sags often
const S_EMPTY := preload("res://assets/audio/sfx/robot/tank_empty.wav")  ## the same "empty" cue as a dry tank

signal battery_changed(value: float, max_value: float)  ## seconds of light left / on a full battery (the HUD bar)
signal battery_empty  ## ran out: the lamp went off (robot hint later)

var battery := BATTERY_S     ## s of light left
var battery_max := BATTERY_S

# visor glow
var visor_energy := 0.35
var visor_range := 0.7       ## m
var visor_angle := 70.0      ## deg (half angle of the cone)
var visor_color := Color(0.45, 1.0, 0.55)  ## green: the face screen turns this colour in the dark too
# flashlight
var flash_energy := 4.0
var flash_range := 5.0       ## m
var flash_angle := 22.0      ## deg (half angle)
var flash_softness := 0.35   ## 0 hard edge .. 1 all falloff (spot_angle_attenuation)
var flash_pitch := 8.0       ## deg down from level
var flash_back := 0.0        ## m the lamp sits back from the visor (the beam lands nearer the robot)
var flash_height := 0.0      ## m above the visor
var flash_color := WARM
# LED skirt
var led_energy := 0.9
var led_range := 0.9         ## m
var led_color := Color(0.85, 0.92, 1.0)

var _visor: SpotLight3D
var _flash: SpotLight3D
var _led: OmniLight3D
var _dark := false
var _flash_want := false
var _led_want := false
var _kv := 0.0   # 0..1 shown amounts (springs)
var _kb := 1.0   # visor beam: off while the flashlight is on
var _kf := 0.0
var _kf_v := 0.0
var _kl := 0.0
var _flick := 0.0
var _front := Vector3.ZERO
var _sag := 1.0      # weak-lamp flicker: a brightness spring knocked down now and then (sags, recovers, overshoots)
var _sag_v := 0.0
var _sag_in := 3.0   # s to the next sag
var _shown := -1.0   # last battery value sent (signal throttle)
var _robot: Node3D
var _empty_player: AudioStreamPlayer


func _ready() -> void:
	add_to_group(GROUP)  # the debug window "Luzes do robô" finds it here
	load_tuning()
	_visor = SpotLight3D.new()
	_visor.name = "VisorGlow"
	_visor.shadow_enabled = false
	add_child(_visor)
	_flash = SpotLight3D.new()
	_flash.name = "Flashlight"
	_flash.shadow_enabled = true
	_flash.shadow_blur = 1.5
	_flash.shadow_caster_mask = 0xFFFFF & ~(1 << (ROBOT_LAYER - 1))  # the robot never shadows its own lamp (it may sit back inside the shell)
	_flash.light_cull_mask = 0xFFFFF & ~(1 << (ROBOT_LAYER - 1))  # nor lights it: pulled back, it lit the shell (human)
	add_child(_flash)
	_led = OmniLight3D.new()
	_led.name = "LedSkirt"
	_led.shadow_enabled = false
	add_child(_led)
	_place()
	for l: Light3D in [_visor, _flash, _led]:
		l.visible = false


## Mount points from the robot model: the visor's front for the face lights, the base for the skirt.
func _place() -> void:
	var visor := get_parent().find_child("Visor", true, false) as VisualInstance3D
	var front := Vector3(0.0, 0.06, -0.09)
	if visor:
		var b: AABB = visor.get_aabb()
		front = get_parent_node_3d().global_transform.affine_inverse() * (visor.global_transform * b.get_center())
		front.z = minf(front.z, -0.05) - 0.012  # just in front of the screen: the shell must not shadow it
	_visor.position = front
	_front = front
	_led.position = Vector3(0.0, 0.025, 0.0)


func set_dark(on: bool) -> void:
	_dark = on


func set_flashlight(on: bool) -> void:
	if on and battery <= 0.0:  # flat: it will not light (the empty cue again)
		_go_empty()
		return
	if on and not _flash_want:
		_flick = 0.22  # a tiny stutter as it catches
		_unshadow_robot()
	_flash_want = on


func toggle_flashlight() -> void:
	set_flashlight(not _flash_want)


func flashlight_on() -> bool:
	return _flash_want


func on_battery_empty() -> void:
	set_flashlight(false)


## Oficina upgrades (Economy flags written on Robot.items): "Lanterna melhor", "Bateria maior".
func better() -> bool:
	return _flag(&"lanterna_plus")


func _flag(k: StringName) -> bool:
	if _robot == null or not is_instance_valid(_robot):
		var n := get_parent()
		while n and not (n is Robot):
			n = n.get_parent()
		_robot = n as Node3D
	return _robot != null and bool((_robot.get(&"items") as Dictionary).get(k, false))


## Drain while lit, refill at the base (any water_station within BASE_REACH), go out when empty.
func _battery_tick(delta: float) -> void:
	var want_max := BATTERY_PLUS_S if _flag(&"bateria_plus") else BATTERY_S
	if want_max != battery_max:  # bought "Bateria maior": the same share, a bigger battery
		battery = battery / battery_max * want_max
		battery_max = want_max
	if _flash_want:
		battery = maxf(battery - delta, 0.0)
		if battery <= 0.0:
			_go_empty()
	if _robot and _at_base():
		battery = minf(battery + battery_max / RECHARGE_S * delta, battery_max)
	if absf(battery - _shown) >= 0.25 or (battery != _shown and (battery <= 0.0 or battery >= battery_max)):
		_shown = battery
		battery_changed.emit(battery, battery_max)


func _at_base() -> bool:
	for st: Node in get_tree().get_nodes_in_group(&"water_station"):
		var s := st as Node3D
		if s and Vector2(s.global_position.x - _robot.global_position.x, s.global_position.z - _robot.global_position.z).length() < BASE_REACH:
			return true
	return false


func _go_empty() -> void:
	on_battery_empty()
	if _empty_player == null:
		_empty_player = AudioStreamPlayer.new()
		_empty_player.stream = S_EMPTY
		_empty_player.volume_db = -14.0
		add_child(_empty_player)
	if _empty_player.is_inside_tree():
		_empty_player.play()
	battery_empty.emit()


## The weak lamp's flicker (Disney, not a strobe): now and then the light sags (a quick dip, as if the
## bulb gasps), then springs back past full and settles. Sooner and deeper on a low battery.
func _sag_tick(delta: float) -> float:
	if better() or not _flash_want:
		_sag = 1.0
		_sag_v = 0.0
		return 1.0
	var low := battery < battery_max * LOW
	_sag_in -= delta
	if _sag_in <= 0.0:
		_sag_in = randf_range(SAG_EVERY.x, SAG_EVERY.y) * (0.3 if low else 1.0)
		_sag_v -= randf_range(9.0, 14.0) * (1.4 if low else 1.0)  # the knock: down fast
	_sag_v += (90.0 * (1.0 - _sag) - 7.0 * _sag_v) * delta  # underdamped: back up, a little past full, settle
	_sag = clampf(_sag + _sag_v * delta, 0.15, 1.2)
	return _sag


func led_on() -> bool:
	return _led_want


func set_led(on: bool) -> void:
	_led_want = on


func _process(delta: float) -> void:
	_battery_tick(delta)
	# visor: a soft ease in / out
	_kv = lerpf(_kv, 1.0 if _dark else 0.0, 1.0 - exp(-4.0 * delta))
	# flashlight: an underdamped spring (overshoots a little, settles), plus a short flicker on switch-on
	var target := 1.0 if _flash_want else 0.0
	_kf_v += (220.0 * (target - _kf) - 18.0 * _kf_v) * delta
	_kf = clampf(_kf + _kf_v * delta, 0.0, 1.25)
	var flick := 1.0
	if _flick > 0.0:
		_flick -= delta
		flick = 0.35 if fmod(_flick, 0.08) < 0.03 else 1.0
	_kl = lerpf(_kl, 1.0 if _led_want else 0.0, 1.0 - exp(-6.0 * delta))

	_tint_screen()
	_dim_trail()
	_visor.visible = _kv * _kb > 0.01
	# the flashlight replaces the visor's beam ahead (they would fight); the screen itself stays lit
	_kb = lerpf(_kb, 0.0 if _flash_want else 1.0, 1.0 - exp(-8.0 * delta))
	_visor.light_energy = visor_energy * _kv * _kb
	_visor.light_color = visor_color
	_visor.spot_range = visor_range
	_visor.spot_angle = visor_angle
	_visor.spot_angle_attenuation = 1.6
	_visor.rotation = Vector3(deg_to_rad(-25.0), 0.0, 0.0)

	_flash.visible = _kf > 0.01
	var good := better()  # the starting lamp is weaker, shorter and narrower ("Lanterna melhor" lifts it)
	_flash.light_energy = flash_energy * (1.0 if good else WEAK_ENERGY) * _kf * flick * _sag_tick(delta)
	_flash.light_color = flash_color
	_flash.spot_range = flash_range * (1.0 if good else WEAK_RANGE)
	_flash.spot_angle = flash_angle * (1.0 if good else WEAK_ANGLE)
	_flash.spot_angle_attenuation = lerpf(0.4, 4.0, clampf(flash_softness, 0.0, 1.0))
	_flash.rotation = Vector3(deg_to_rad(-flash_pitch), 0.0, 0.0)
	_flash.position = _front + Vector3(0.0, -0.005 + flash_height, flash_back)

	_led.visible = _kl > 0.01
	_led.light_energy = led_energy * _kl
	_led.light_color = led_color
	_led.omni_range = led_range
	_led.omni_attenuation = 1.4


## Every tunable number above (the debug window's list).
const PROPS: Array[StringName] = [&"visor_energy", &"visor_range", &"visor_angle", &"flash_energy", &"flash_range",
	&"flash_angle", &"flash_softness", &"flash_pitch", &"flash_back", &"flash_height", &"led_energy", &"led_range"]
const COLORS: Array[StringName] = [&"visor_color", &"flash_color", &"led_color"]


func load_tuning() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(TUNING) != OK:
		return
	for p: StringName in PROPS:
		if cfg.has_section_key("lights", String(p)):
			set(p, float(cfg.get_value("lights", String(p))))
	for c: StringName in COLORS:
		if cfg.has_section_key("colors", String(c)):
			set(c, Color.html(str(cfg.get_value("colors", String(c)))))


func save_tuning(ambient := -1.0) -> void:
	var cfg := ConfigFile.new()
	for p: StringName in PROPS:
		cfg.set_value("lights", String(p), snappedf(float(get(p)), 0.001))
	for c: StringName in COLORS:
		cfg.set_value("colors", String(c), (get(c) as Color).to_html(false))
	if ambient >= 0.0:
		cfg.set_value("scene", "ambient_energy", snappedf(ambient, 0.001))
	cfg.save(TUNING)


## In the dark the face screen itself glows in the visor colour (human: "os olhos acendem verde"):
## its white idle screen eases to visor_color and a bit brighter; back to white in the light.
var _screen0 := Color(-1, 0, 0)
var _em0 := 0.35


func _tint_screen() -> void:
	var m := get_parent() as RobotModel
	if m == null or m.visor_mat == null:
		return
	if _screen0.r < 0.0:
		var s0 = m.visor_mat.get_shader_parameter(&"screen")  # null until someone set it: the shader default
		_screen0 = s0 if s0 is Color else Color(0.93, 0.96, 1.0)
		var e0 = m.visor_mat.get_shader_parameter(&"idle_emission")
		_em0 = float(e0) if e0 != null else 0.35
	m.visor_mat.set_shader_parameter(&"screen", _screen0.lerp(visor_color, _kv))
	m.visor_mat.set_shader_parameter(&"idle_emission", lerpf(_em0, 0.9, _kv))


## The robot's meshes go to ROBOT_LAYER only (the camera and the mirror still see them), so the lamp's
## shadow_caster_mask can skip them. Redone on every switch-on: hats and gear may have changed.
func _unshadow_robot() -> void:
	var m := get_parent()
	if m == null:
		return
	for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
		g.set_layer_mask_value(ROBOT_LAYER, true)
		g.set_layer_mask_value(1, false)


var trail_dark := 0.12  ## the run trail's brightness in the dark (1 = as in the light)


func _dim_trail() -> void:
	var r := get_parent().get_parent()
	while r and not r is Robot:
		r = r.get_parent()
	if r and (r as Robot).trail:
		(r as Robot).trail.set_light(lerpf(1.0, trail_dark, _kv))
