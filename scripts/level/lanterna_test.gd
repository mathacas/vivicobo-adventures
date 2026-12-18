extends Node
## Dark-house test for the robot's lights (RobotLights). Loads Fase 1 with every light off and almost
## no ambient, then lets you play with the visor glow, the flashlight and the LED skirt:
##   R3 / T: flashlight on/off   ·   L3 / Y: LED skirt on/off   ·   F2: debug window "Luzes do robô"
## Played as the level "Fase 1 escura" (scenes/levels/fase1_escura.tscn, Levels.LIST); also scenes/test/lanterna_test.tscn.

## The level to darken (Fase 1 escura: fase1; Mercadinho escuro: mercadinho).
@export var level_scene: PackedScene = preload("res://scenes/levels/fase1.tscn")

var _level: Node
var _lights: RobotLights


func _ready() -> void:
	_level = level_scene.instantiate()
	add_child(_level)
	for i in 6:
		await get_tree().process_frame
	_darken()
	var robot = _level.get("robot")
	if robot and robot.model():
		_lights = robot.model().lights
		_lights.set_dark(true)
	var host := DebugWindowHost.new()  # F2: the "Luzes do robô" debug window
	host.title = "Luzes do robô"
	host.window_scene = load("res://scenes/debug/robot_lights_window.tscn")
	add_child(host)


func _darken() -> void:
	for we: WorldEnvironment in _level.find_children("*", "WorldEnvironment", true, false):
		var env := we.environment
		if env == null:
			continue
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.0, 0.0, 0.01)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.35, 0.38, 0.6)
		var cfg := ConfigFile.new()
		env.ambient_light_energy = float(cfg.get_value("scene", "ambient_energy", 0.03)) if cfg.load(RobotLights.TUNING) == OK else 0.03
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.volumetric_fog_enabled = false
		env.sdfgi_enabled = false
		env.ssil_enabled = false
	for l: Light3D in _level.find_children("*", "Light3D", true, false):
		if not _is_robot_light(l) and not l.is_in_group(&"practical_lights"):  # fridges, exit sign, lamps stay on
			l.visible = false
	for p: ReflectionProbe in _level.find_children("*", "ReflectionProbe", true, false):
		p.visible = false


func _is_robot_light(n: Node) -> bool:
	while n:
		if n is RobotLights:
			return true
		n = n.get_parent()
	return false


func _input(event: InputEvent) -> void:
	if _lights == null:
		return
	var flash: bool = event.is_action_pressed(GameInput.FLASHLIGHT) \
		or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T)
	if flash:
		_lights.toggle_flashlight()
		get_viewport().set_input_as_handled()  # R3 here is the flashlight, not the debug hat cycle
	elif (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Y) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_LEFT_STICK):
		_lights.set_led(not _lights._led_want)
		get_viewport().set_input_as_handled()


