@tool
class_name UIIconToggle
extends UITextButton
## Icon button that CYCLES through states: each click goes to the next one (after the last, back
## to the first). Shows the icon of the current state; the tooltip names it. E.g. Day ⇄ Night,
## Sound ⇄ Mute. Look = UITextButton (`variant`). Not a pressed / unpressed toggle: the icon IS the state.
## Icons come from the UI icon sheet (UIIcon.Icon), drawn at a whole scale in the button's text
## color (follows hover / pressed / disabled like a text would, and goes down 2 px when pressed).

signal state_changed(state: int)

## Icon of each state, in click order.
@export var icons: Array[UIIcon.Icon] = [UIIcon.Icon.SUN, UIIcon.Icon.MOON]:
	set(value):
		icons = value
		state = state
## Name of each state (tooltip). Same order as `icons`.
@export var state_names: PackedStringArray = ["Dia", "Noite"]:
	set(value):
		state_names = value
		_update_tooltip()
## Current state (index into `icons`).
@export var state := 0:
	set(value):
		state = clampi(value, 0, maxi(icons.size() - 1, 0))
		_update_tooltip()
		queue_redraw()
## A real pressed / unpressed toggle (sets toggle_mode): the state FOLLOWS button_pressed
## (state 0 = up, 1 = pressed; never cycles on its own), with the pressed look. E.g. the lock
## of Keep proportion: [UNLOCK, LOCK].
@export var follow_pressed := false:
	set(value):
		follow_pressed = value
		if value:
			toggle_mode = true
		_sync_pressed()
## Tooltip before the state name ("Hora: " -> "Hora: Noite").
@export var tooltip_prefix := "":
	set(value):
		tooltip_prefix = value
		_update_tooltip()
## Screen pixels per art pixel of the icon.
## Small icon (7x7, row 1 of the icon sheet).
@export var small := false:
	set(value):
		small = value
		_fit()
		queue_redraw()
@export_range(1, 6) var pixel_scale := UIPalette.ICON_SCALE:
	set(value):
		pixel_scale = value
		_fit()
		queue_redraw()
## "On a colored header" state (the X over a Banner / tinted UIWindowHeader): the icon takes the
## header's text color and hover goes 1 ramp step lighter (UIPalette.STEP_HOVER), never the
## yellow ACCENT and never fading. Transparent (alpha 0) = the theme's colors (GHOST look).
@export var ink := Color(0, 0, 0, 0):
	set(value):
		ink = value
		_apply_ink()


func _init() -> void:
	super()  # UITextButton: SECONDARY look, no focus.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	text = ""
	_fit()


func _ready() -> void:
	_update_tooltip()
	toggled.connect(func(_on: bool) -> void: _sync_pressed())
	if not Engine.is_editor_hint():
		pressed.connect(func() -> void:
			if not follow_pressed:
				next())


## Goes to the next state (wraps) and emits state_changed.
func next() -> void:
	if icons.size() > 0:
		set_state((state + 1) % icons.size())


## Sets the state; emit = false to only show it (e.g. syncing with the game).
func set_state(i: int, emit := true) -> void:
	var old := state
	state = i
	if emit and state != old:
		state_changed.emit(state)


## follow_pressed: shows button_pressed (also after set_pressed_no_signal, at the next draw).
func _sync_pressed() -> void:
	if follow_pressed:
		set_state(1 if button_pressed else 0, false)


func state_name() -> String:
	return state_names[state] if state < state_names.size() else str(state)


func _update_tooltip() -> void:
	tooltip_text = tooltip_prefix + state_name()


## Room for the icon + PAD_M each side, one row tall (Button's own minimum ignores the icon).
func _fit() -> void:
	var side := UIIcon.side(_small()) * pixel_scale
	custom_minimum_size = Vector2(side + UIPalette.PAD_M * 2, maxi(UIPalette.ROW_HEIGHT, side + UIPalette.PAD_S))


const INK_COLORS: Array[StringName] = [&"font_color", &"font_hover_color",
		&"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color"]


func _apply_ink() -> void:
	if ink.a == 0.0:
		for n in INK_COLORS:
			remove_theme_color_override(n)
	else:
		var hover := UIPalette.ramp_step(ink, UIPalette.STEP_HOVER)
		add_theme_color_override(&"font_color", ink)
		add_theme_color_override(&"font_hover_color", hover)
		add_theme_color_override(&"font_pressed_color", ink)
		add_theme_color_override(&"font_hover_pressed_color", hover)
		add_theme_color_override(&"font_disabled_color", UIPalette.ramp_step(ink, UIPalette.STEP_DISABLED))
	queue_redraw()


## Small only once the sheet has the small row.
func _small() -> bool:
	return small and UIIcon.has_small()


func _draw() -> void:
	if icons.is_empty():
		return
	var mode := get_draw_mode()
	var color_name := &"font_color"
	var box_name := &"normal"
	match mode:
		DRAW_HOVER:
			color_name = &"font_hover_color"
			box_name = &"hover"
		DRAW_PRESSED, DRAW_HOVER_PRESSED:
			color_name = &"font_pressed_color"
			box_name = &"pressed"
		DRAW_DISABLED:
			color_name = &"font_disabled_color"
			box_name = &"disabled"
	# Same shift as a text label: the pressed box has more margin on top than below.
	var sb := get_theme_stylebox(box_name)
	var shift := 0.0
	if sb:
		shift = floorf((sb.get_margin(SIDE_TOP) - sb.get_margin(SIDE_BOTTOM)) / 2.0)
	var side := UIIcon.side(_small()) * pixel_scale
	var pos := Vector2(floorf((size.x - side) / 2.0), floorf((size.y - side) / 2.0) + shift)
	var shown := state
	if follow_pressed:
		shown = mini(1 if button_pressed else 0, icons.size() - 1)  # set_pressed_no_signal too.
	var i: int = icons[shown]
	UIIcon.draw_icon(self, i, Rect2(pos, Vector2(side, side)), _small(), get_theme_color(color_name))
