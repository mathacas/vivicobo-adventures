class_name MenuScreen
extends Control
## Base of the menu screens (hub menu, Loja, Contratos, results): the shared input language and the hint bar.
##   plain press = navigation (up/down move, left/right adjust, Q/E tabs, accept chooses, back leaves);
##   irreversible actions use DSMolds.HoldButton (hold accept, ring), never a plain press.
## Navigation is polled (just pressed + hold to repeat), not read from events: a stick drifting past the deadzone
## would otherwise scroll a list on its own. Subclasses override _nav / _side / _tab / _accept / _cancel and build in `build()`.
## Every action plays its UiSfx cue.

const REPEAT_FIRST := 0.38
const REPEAT_EVERY := 0.12

var hints: PauseMenu.MenuHints
var _repeat_t := 0.0


func _ready() -> void:
	CoinCounter.shared()
	GameInput.ensure()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not get_parent() is Control:  # inside a CanvasLayer (in a level) there is no parent rect: follow the viewport
		_fit_viewport()
		get_viewport().size_changed.connect(_fit_viewport)
	build()
	hints = PauseMenu.MenuHints.new()
	hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hints.offset_bottom = -HudStyle.SAFE
	add_child(hints)
	if not Input.get_connected_joypads().is_empty():
		hints.use_pad(Input.get_connected_joypads()[0])


func build() -> void:
	pass


func _fit_viewport() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size


func _nav(_d: int) -> void:
	pass


func _side(_d: int) -> void:
	pass


func _tab(_d: int) -> void:
	pass


func _accept() -> void:
	pass


func _cancel() -> void:
	pass


## A veil + a centered fixed-size card; returns the card (its first child is where the screen puts its column).
func make_card(w: float, h: float, veil_alpha := 0.85) -> PanelContainer:
	var veil := ColorRect.new()
	veil.color = Color(HudStyle.NIGHT, veil_alpha)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var card := DSMolds.card(w, h)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.offset_left = -w * 0.5
	card.offset_right = w * 0.5
	card.offset_top = -h * 0.5
	card.offset_bottom = h * 0.5
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	add_child(card)
	return card


## The card rises stretched, overshoots squashed and settles (Disney); `delay` staggers sibling cards.
static func rise(node: Control, delay := 0.0) -> void:
	node.modulate.a = 0.0
	node.scale = Vector2(0.8, 0.8)
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, ^"modulate:a", 1.0, 0.18)
	t.parallel().tween_property(node, ^"scale", Vector2(0.97, 1.05), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(node, ^"scale", Vector2(1.03, 0.98), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(node, ^"scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	var dir := int(Input.is_action_pressed(GameInput.MENU_DOWN)) - int(Input.is_action_pressed(GameInput.MENU_UP))
	if Input.is_action_just_pressed(GameInput.MENU_UP) or Input.is_action_just_pressed(GameInput.MENU_DOWN):
		if dir != 0:
			_nav(dir)
		_repeat_t = REPEAT_FIRST
	elif dir != 0:
		_repeat_t -= delta
		if _repeat_t <= 0.0:
			_nav(dir)
			_repeat_t = REPEAT_EVERY
	if Input.is_action_just_pressed(GameInput.MENU_LEFT):
		_side(-1)
	elif Input.is_action_just_pressed(GameInput.MENU_RIGHT):
		_side(1)
	if Input.is_action_just_pressed(GameInput.TAB_PREV):
		_tab(-1)
	elif Input.is_action_just_pressed(GameInput.TAB_NEXT):
		_tab(1)
	if Input.is_action_just_pressed(GameInput.MENU_ACCEPT):
		_accept()
	elif Input.is_action_just_pressed(GameInput.MENU_BACK) or Input.is_action_just_pressed(GameInput.PAUSE):
		_cancel()


func _input(event: InputEvent) -> void:
	if hints == null:
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		hints.use_pad(event.device)
	elif event is InputEventKey or event is InputEventMouseButton:
		hints.use_keys()
