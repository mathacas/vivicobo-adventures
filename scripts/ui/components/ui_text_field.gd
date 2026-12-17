@tool
class_name UITextField
extends LineEdit
## Text field of the design system (skin pieces "field_normal" / "field_focus" from the theme).
## States: empty (placeholder in SOFT), filled, focused (yellow frame), read-only
## (`editable` off: grayed text), INVALID (`invalid` on: red frame + red text, e.g. a repeated
## name; say why in the tooltip). Takes focus only on click (to type); Enter / clicking away
## releases it, so Space goes back to the game.

## Red frame and text: the value can't be used (empty, repeated, reserved...).
@export var invalid := false:
	set(value):
		invalid = value
		_apply_state()
## On-screen keyboard (planos/ui-navegacao.md, 4), opened by A on the field in a menu with a
## UIFocusCursor: AUTO = when the last press came from a gamepad; ALWAYS; NEVER.
enum ScreenKeyboard { AUTO, ALWAYS, NEVER }
## Which one: the full keyboard, or a UIKeypad mode.
enum Keyboard { TEXT, PHONE, NUMBER, PIN }

## Motions of the on-screen keyboard (rule 53): from below, or from above when it goes on top.
const MOTION_RISE := preload("res://assets/ui/motion/motion_rise.tres")
const MOTION_DROP := preload("res://assets/ui/motion/motion_drop.tres")

## The on-screen keyboard is open on this field: it shows the focus look (the focus is on the keys).
var _editing_highlight := false

@export var screen_keyboard := ScreenKeyboard.AUTO
@export var keyboard := Keyboard.TEXT

## The on-screen keyboard closed: `confirmed` = OK (the text stays), else canceled (the text
## went back to what it was).
signal screen_keyboard_closed(confirmed: bool)

## Small field (the slider's number field height) instead of the normal one.
@export var small := false:
	set(value):
		small = value
		theme_type_variation = &"UIFieldSmall" if value else &""


func _init() -> void:
	focus_mode = Control.FOCUS_CLICK
	context_menu_enabled = false
	caret_blink = true  # The cursor blinks (yellow, from the theme): it never reads as a letter.
	select_all_on_focus = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	text_submitted.connect(func(_t: String) -> void: release_focus())


func _apply_state() -> void:
	if invalid:
		add_theme_color_override(&"font_color", UIPalette.DANGER)
	else:
		remove_theme_color_override(&"font_color")
	queue_redraw()


func _draw() -> void:
	if _editing_highlight and not has_focus():
		# The on-screen keyboard is typing here (the real focus is on its keys): the focus look.
		var box := get_theme_stylebox(&"focus")
		if box:
			draw_style_box(box, Rect2(Vector2.ZERO, size.floor()))
	if invalid and UISkin.flat:
		# A skin (rule 79): the field's own rounded outline, in DANGER.
		var radius := int(UISkin.flat.call(&"tok", &"radius_small", 4))
		var bw := int(UISkin.flat.call(&"tok", &"border_width", 1))
		draw_style_box(UISkin.flat.call(&"box", Color(0, 0, 0, 0), UIPalette.DANGER, maxi(bw, 1), radius),
				Rect2(Vector2.ZERO, size))
	elif invalid:
		# 1 art px frame over the skin's outline, whole pixels.
		draw_rect(Rect2(Vector2.ZERO, size.floor()).grow(-0.5), UIPalette.DANGER, false, 1.0)


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)


## Whether A opens the on-screen keyboard (`gamepad` = the last press came from one).
func wants_screen_keyboard(gamepad: bool) -> bool:
	match screen_keyboard:
		ScreenKeyboard.ALWAYS:
			return true
		ScreenKeyboard.NEVER:
			return false
	return gamepad


## Opens the on-screen keyboard (UIKeyboard, or a UIKeypad) in a UIModal at the bottom of the
## screen, typing straight into this field. OK keeps the text, B / Esc puts back the old one;
## either way the focus comes back here.
func open_screen_keyboard() -> UIModal:
	var before := text
	var kb: UIKeyGrid
	if keyboard == Keyboard.TEXT:
		kb = UIKeyboard.new()
	else:
		var pad := UIKeypad.new()
		pad.mode = keyboard - 1
		kb = pad
	kb.max_length = max_length
	kb.target = self
	if secret:
		kb.secret = true
	var win := UIGroupPanel.new()
	win.title = placeholder_text if placeholder_text != "" else "Texto"
	win.padding = UIPalette.PAD_L
	win.add_child(kb)
	# Rule 53: no veil (this field stays in sight), the floating shadow instead, slides in from
	# below; from above when the keyboard at the bottom would cover this field.
	var m := UIModal.new()
	m.dimmed = false
	m.float_shadow = true
	m.free_on_close = true
	m.add_child(win)
	var host := _theme_host()
	host.add_child(m)
	var on_top := _covered_by_keyboard(win.get_combined_minimum_size().y)
	m.dock_bottom = not on_top
	m.dock_top = on_top
	m.motion = MOTION_DROP if on_top else MOTION_RISE
	_editing_highlight = true
	queue_redraw()
	m.closed.connect(func() -> void:
		_editing_highlight = false
		queue_redraw())
	kb.submitted.connect(func(_t: String) -> void: _close_keyboard(m, true))
	kb.canceled.connect(func() -> void:
		text = before
		_close_keyboard(m, false))
	m.cancelled.connect(func() -> void:
		if text != before:
			text = before
		_close_keyboard(m, false))
	m.open()
	return m


func _close_keyboard(m: UIModal, ok: bool) -> void:
	if not is_instance_valid(m) or m.is_queued_for_deletion():
		return
	m.close()
	grab_focus.call_deferred()
	screen_keyboard_closed.emit(ok)


## Whether a keyboard `height` px tall, docked at the bottom, would cover this field.
func _covered_by_keyboard(height: float) -> bool:
	if not is_inside_tree():
		return false
	var area := get_viewport_rect().size
	var top := area.y - height - UIPalette.PAD_XL - UIFloatShadow.DEFAULT_OFFSET
	return get_global_rect().end.y > top


## The nearest ancestor with a theme (the keys look like the rest of the UI); else the root.
func _theme_host() -> Node:
	var p := get_parent()
	while p:
		if p is Control and (p as Control).theme != null:
			return p
		p = p.get_parent()
	return get_tree().root
