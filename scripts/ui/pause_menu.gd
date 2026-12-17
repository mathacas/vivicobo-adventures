class_name PauseMenu
extends CanvasLayer
## Pause menu (Esc / Start): Continuar, the levels (Levels.LIST, current one tagged), Reiniciar fase,
## Sair do jogo. Pauses the game through TimeFlow (reason &"pause_menu"); this layer runs ALWAYS, the
## robot, camera and HUD stop with the tree, so no input reaches them while it is open.
## Look: a HudStyle paper card over a dark veil. Feel (Disney): the card rises with a stretch,
## overshoots with a squash and settles; the selected row swells with overshoot; closing anticipates
## (a small swell) before it shrinks away.

const REASON := &"pause_menu"

var _veil: ColorRect
var _card: PanelContainer
var _rows: Array[Dictionary] = []  # {box, label, action: Callable}
var _sel := 0
var _open := false
var _anim: Tween
var _hints: MenuHints


## The menu controls in the HUD hint bar style (HintBar: device-aware Kenney prompt icons).
class MenuHints extends HintBar:
	func _entries() -> Array:
		if device == Device.KEYS:
			return [[["keyboard_arrows_vertical"], "Escolher"], [["keyboard_enter"], "Confirmar"], [["keyboard_escape"], "Voltar"]]
		if device == Device.PS:
			return [[["playstation_dpad_vertical"], "Escolher"], [["playstation_button_cross"], "Confirmar"], [["playstation_button_circle"], "Voltar"]]
		return [[["xbox_dpad_vertical"], "Escolher"], [["xbox_button_a"], "Confirmar"], [["xbox_button_b"], "Voltar"]]


func _ready() -> void:
	layer = 50  # over the HUD
	process_mode = Node.PROCESS_MODE_ALWAYS
	_veil = ColorRect.new()
	_veil.color = Color(HudStyle.NIGHT, 0.6)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_veil)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# controls hint at the bottom, where the HUD hint bar sits (same icons, size and pill; follows the device)
	_hints = MenuHints.new()
	_hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.offset_bottom = -HudStyle.SAFE
	if not Input.get_connected_joypads().is_empty():
		_hints.use_pad(Input.get_connected_joypads()[0])
	add_child(center)
	add_child(_hints)
	_card = HudStyle.panel(HudStyle.paper(36, 40, 32))
	_card.custom_minimum_size.x = 520
	center.add_child(_card)
	_card.resized.connect(func() -> void: _card.pivot_offset = _card.size * 0.5)
	var col := HudStyle.stack(true, 6)
	_card.add_child(col)
	var title := HudStyle.title("Pausa", 64, HudStyle.PURPLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_add_row(col, "Continuar", close)
	col.add_child(_caption("FASE"))
	var cur := Levels.index_of(_current_scene())
	for i in Levels.LIST.size():
		var lv: Dictionary = Levels.LIST[i]
		_add_row(col, lv.name, _go.bind(lv.scene), i == cur)
	col.add_child(_caption(""))
	_add_row(col, "Reiniciar fase", _restart)
	_add_row(col, "Sair do jogo", func() -> void: get_tree().quit())
	visible = false


func _caption(text: String) -> Control:
	var l := HudStyle.body(text, 20, HudStyle.INK_SOFT, 700)
	l.custom_minimum_size.y = 34
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


func _add_row(parent: Control, text: String, action: Callable, current := false) -> void:
	var box := HudStyle.panel(HudStyle.box(Color(HudStyle.LAVENDER, 0.0), 20, 22, 10))
	var line := HudStyle.stack(false, 14)
	box.add_child(line)
	var l := HudStyle.title(text, 34, HudStyle.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(l)
	if current:
		var tag := HudStyle.panel(HudStyle.box(HudStyle.MINT_SOFT, 14, 14, 2))
		tag.add_child(HudStyle.body("atual", 20, HudStyle.MINT.darkened(0.35), 700))
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(tag)
	box.resized.connect(func() -> void: box.pivot_offset = box.size * 0.5)
	parent.add_child(box)
	_rows.append({"box": box, "label": l, "action": action})


func is_open() -> bool:
	return _open


func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	TimeFlow.hold(REASON)
	_show_hud_hints(false)
	_sel = 0
	_paint_rows(true)
	if _anim:
		_anim.kill()
	_veil.modulate.a = 0.0
	_hints.modulate.a = 0.0
	_card.modulate.a = 0.0
	_card.scale = Vector2(0.55, 0.55)
	_anim = create_tween()
	# veil first (the room dims a beat before the card arrives: anticipation)
	_anim.tween_property(_veil, ^"modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_anim.parallel().tween_property(_hints, ^"modulate:a", 1.0, 0.2).set_delay(0.08)
	_anim.parallel().tween_property(_card, ^"modulate:a", 1.0, 0.12).set_delay(0.05)
	# rise stretched, overshoot squashed, settle
	_anim.parallel().tween_property(_card, ^"scale", Vector2(0.94, 1.08), 0.13).set_delay(0.05) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim.tween_property(_card, ^"scale", Vector2(1.05, 0.96), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_anim.tween_property(_card, ^"scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not _open:
		return
	_open = false
	if _anim:
		_anim.kill()
	_anim = create_tween()
	# anticipation: a little swell, then shrink away
	_anim.tween_property(_card, ^"scale", Vector2(1.04, 1.04), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_anim.tween_property(_card, ^"scale", Vector2(0.6, 0.6), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_anim.parallel().tween_property(_card, ^"modulate:a", 0.0, 0.12).set_delay(0.03)
	_anim.parallel().tween_property(_veil, ^"modulate:a", 0.0, 0.16)
	_anim.parallel().tween_property(_hints, ^"modulate:a", 0.0, 0.12)
	_anim.tween_callback(func() -> void: visible = false)
	TimeFlow.release(REASON)  # the game runs again at once (the card leaves over it)
	_show_hud_hints(true)


func _unhandled_input(event: InputEvent) -> void:
	# Start / Esc are buttons: their events are clean presses
	if event.is_action_pressed(GameInput.PAUSE):
		if _open:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
		return
	if _open and (event.is_action(GameInput.MENU_UP) or event.is_action(GameInput.MENU_DOWN)
			or event.is_action(GameInput.MENU_ACCEPT) or event.is_action(GameInput.MENU_BACK)):
		get_viewport().set_input_as_handled()


## Navigation is polled (just pressed + hold to repeat), not read from events: the left stick sends
## an event on every small change of the axis, so a stick held (or drifting) past the deadzone
## scrolled through the whole list on its own.
const REPEAT_FIRST := 0.38
const REPEAT_EVERY := 0.12
var _repeat_t := 0.0


func _process(delta: float) -> void:
	if not _open:
		return
	var dir := 0
	if Input.is_action_pressed(GameInput.MENU_UP):
		dir -= 1
	if Input.is_action_pressed(GameInput.MENU_DOWN):
		dir += 1
	if Input.is_action_just_pressed(GameInput.MENU_UP) or Input.is_action_just_pressed(GameInput.MENU_DOWN):
		if dir != 0:
			_move(dir)
		_repeat_t = REPEAT_FIRST
	elif dir != 0:
		_repeat_t -= delta
		if _repeat_t <= 0.0:
			_move(dir)
			_repeat_t = REPEAT_EVERY
	if Input.is_action_just_pressed(GameInput.MENU_ACCEPT):
		_press()
	elif Input.is_action_just_pressed(GameInput.MENU_BACK):
		close()


func _move(d: int) -> void:
	_sel = wrapi(_sel + d, 0, _rows.size())
	_paint_rows(false)


## Selected row: lavender pill, purple text, swells with overshoot; the others ease back.
func _paint_rows(instant: bool) -> void:
	for i in _rows.size():
		var r: Dictionary = _rows[i]
		var on := i == _sel
		var box: PanelContainer = r.box
		var sb := box.get_theme_stylebox(&"panel") as HudStyle.Squircle
		sb.top = Color(HudStyle.LAVENDER, 1.0 if on else 0.0)
		sb.bottom = sb.top
		box.queue_redraw()
		(r.label as Label).add_theme_color_override(&"font_color", HudStyle.PURPLE_DEEP if on else HudStyle.INK)
		var target := Vector2(1.06, 1.06) if on else Vector2.ONE
		if instant:
			box.scale = target
			continue
		var t := box.create_tween()
		if on:
			t.tween_property(box, ^"scale", Vector2(0.97, 0.97), 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.tween_property(box, ^"scale", target, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			t.tween_property(box, ^"scale", target, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Confirm: the row gives a quick squash (press) before acting.
func _press() -> void:
	var r: Dictionary = _rows[_sel]
	var box: PanelContainer = r.box
	var t := box.create_tween()
	t.tween_property(box, ^"scale", Vector2(1.1, 0.92), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(box, ^"scale", Vector2(1.06, 1.06), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	(r.action as Callable).call()


func _go(scene: String) -> void:
	TimeFlow.release(REASON)
	get_tree().change_scene_to_file.call_deferred(scene)


func _restart() -> void:
	TimeFlow.release(REASON)
	get_tree().reload_current_scene.call_deferred()


func _current_scene() -> String:
	# the menu is a child of the level (TestRoom._spawn_player)
	var s := get_parent()
	return s.scene_file_path if s else ""


## The hint follows the last device used, like the HUD's (CleanHud._input).
func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_hints.use_pad(event.device)
	elif event is InputEventKey or event is InputEventMouseButton:
		_hints.use_keys()


## The HUD's own hint bar (game controls) hides while the menu shows its controls in the same spot.
func _show_hud_hints(on: bool) -> void:
	var level := get_parent()
	var hud: CleanHud = level.get(&"hud") if level else null
	if hud and hud.hint_bar:
		hud.hint_bar.visible = on
