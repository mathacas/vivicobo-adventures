class_name HubStation
extends Area3D
## An interactable station of the hub (HubLevel): when the robot drives into its area a prompt pops up
## over it ("Triângulo/Y: <verb>", hint bar mold: Kenney glyph + label on the hint bar's night pill), and CUSTOMIZE
## (T / triangle-Y) emits `used(id)`. The level routes it (terminal menu, customizer) and re-emits it as
## HubLevel.station_used, where other systems (shop, gacha, economy) hook in.
## Feel (Disney): the prompt pops in stretched, overshoots squashed and settles; it ducks away with a
## small swell first.

signal used(id: StringName)

const ICONS := {
	HintBar.Device.KEYS: "keyboard_t", HintBar.Device.XBOX: "xbox_button_y", HintBar.Device.PS: "playstation_button_triangle",
}

var id := &""
var verb := "Usar"          ## the prompt text (pt-BR, player-facing)
var prompt_h := 0.7         ## prompt anchor height over the station origin (m)
var robot: Robot
var hud: CleanHud

var _near := false
var _pill: PanelContainer
var _icon: TextureRect
var _anim: Tween


## A station of `radius` m around `pos` (its front, where the robot parks to use it).
static func make(id_: StringName, verb_: String, pos: Vector3, radius: float) -> HubStation:
	var s := HubStation.new()
	s.id = id_
	s.verb = verb_
	s.name = "Station_" + String(id_)
	s.position = pos
	s.monitorable = false
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 0.4
	cs.shape = cyl
	cs.position.y = 0.2
	s.add_child(cs)
	return s


func _ready() -> void:
	add_to_group(&"hub_station")
	body_entered.connect(func(b: Node3D) -> void: if b is Robot: _set_near(true))
	body_exited.connect(func(b: Node3D) -> void: if b is Robot: _set_near(false))


func is_near() -> bool:
	return _near


func _input(event: InputEvent) -> void:
	if not _near or TimeFlow.is_held() or not event.is_action_pressed(GameInput.CUSTOMIZE):
		return
	if robot and (robot.wheel_open or robot.is_hopping()):
		return
	get_viewport().set_input_as_handled()  # not a scan
	_press()
	used.emit(id)


func _set_near(on: bool) -> void:
	if on == _near:
		return
	_near = on
	if hud == null:
		return
	if _pill == null:
		_build_pill()
	if _anim:
		_anim.kill()
	_anim = _pill.create_tween()
	if on:
		_icon.texture = load(HintBar.ICON_PATH % ICONS.get(hud.hint_bar.device if hud.hint_bar else HintBar.Device.KEYS, "keyboard_t"))
		_pill.visible = true
		_pill.modulate.a = 0.0
		_pill.scale = Vector2(0.6, 0.6)
		_anim.tween_property(_pill, ^"modulate:a", 1.0, 0.1)
		_anim.parallel().tween_property(_pill, ^"scale", Vector2(0.9, 1.12), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_anim.tween_property(_pill, ^"scale", Vector2(1.08, 0.94), 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_anim.tween_property(_pill, ^"scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_anim.tween_property(_pill, ^"scale", Vector2(1.06, 1.06), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_anim.tween_property(_pill, ^"scale", Vector2(0.5, 0.5), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_anim.parallel().tween_property(_pill, ^"modulate:a", 0.0, 0.12)
		_anim.tween_callback(func() -> void: _pill.visible = false)


## Pressed: the pill squashes like a button and springs back.
func _press() -> void:
	if _pill == null or not _pill.visible:
		return
	var t := _pill.create_tween()
	t.tween_property(_pill, ^"scale", Vector2(1.12, 0.88), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_pill, ^"scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_pill() -> void:
	_pill = HudStyle.panel(HudStyle.box(Color(HudStyle.NIGHT, 0.72), 999, 18, 6))  # the hint bar pill (light glyphs)
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HudStyle.stack(false, 8)
	_pill.add_child(row)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(HintBar.ICON, HintBar.ICON)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_icon)
	var l := HudStyle.title(verb, 24, HudStyle.PAPER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	_pill.visible = false
	hud.add_child(_pill)
	_pill.resized.connect(func() -> void: _pill.pivot_offset = Vector2(_pill.size.x * 0.5, _pill.size.y))


## The pill floats over the station on screen (bottom centre on the anchor).
func _process(_delta: float) -> void:
	if _pill == null or not _pill.visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := global_position + Vector3(0, prompt_h, 0)
	if cam.is_position_behind(p):
		return
	_pill.position = cam.unproject_position(p) - Vector2(_pill.size.x * 0.5, _pill.size.y)
