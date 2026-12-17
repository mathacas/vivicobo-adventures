@tool
class_name UIColorChoice
extends HBoxContainer
## A row of colour samples, ONE selected (exclusive, like UIChoiceRow, but the options are
## colours): each sample is a box with the INK outline; the selected one gets the YELLOW ring.
## Clicking the selected one keeps it. When to use: a few fixed colours where seeing them beats
## naming them (the pens of UISketchPad). An editable colour of the Paleta Vivi: UIColorPicker.

signal color_selected(index: int)

## The colours, in order.
@export var colors: Array[Color] = []:
	set(v):
		colors = v
		_build()
## Their names (tooltips), same order; missing = #rrggbb.
@export var names: Array[String] = []:
	set(v):
		names = v
		_build()
## The selected index.
@export var selected := 0:
	set(v):
		selected = v
		_sync()
## Side of each sample (art px), outline and ring room included.
const CELL := 11

var _buttons: Array[Button] = []


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_S)


func _ready() -> void:
	_build()


## The colour selected now.
func color() -> Color:
	return colors[selected] if selected >= 0 and selected < colors.size() else Color.WHITE


func set_selected_no_signal(i: int) -> void:
	selected = i


func _build() -> void:
	if not is_inside_tree():
		return
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	for i in colors.size():
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE  # DS: focus comes from the UIFocusCursor, never by itself.
		b.flat = true
		b.custom_minimum_size = Vector2(CELL, CELL)
		if UISkin.flat:  # A skin: the sample's own square, never stretched by the row (the focus
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # ring hugged a taller box).
		b.tooltip_text = names[i] if i < names.size() else "#" + colors[i].to_html(false)
		for st in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(func() -> void:
			selected = i
			color_selected.emit(i))
		b.draw.connect(_draw_sample.bind(b, i))
		add_child(b)
		_buttons.append(b)
	_sync()


func _sync() -> void:
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == selected)
		_buttons[i].queue_redraw()


func _draw_sample(b: Button, i: int) -> void:
	var r := Rect2(Vector2.ZERO, Vector2(CELL, CELL))
	if UISkin.flat:  # A skin (rule 79): slightly rounded samples with a soft rim, the ring around.
		var ci := b.get_canvas_item()
		if i == selected or b.has_focus() or b.is_hovered():
			(UISkin.flat.call(&"box", Color(0, 0, 0, 0), UIPalette.ACCENT, 1, 3) as StyleBox).draw(ci, r)
		(UISkin.flat.call(&"box", colors[i], Color(UIPalette.TEXT_ON_LIGHT, 0.3), 1, 2) as StyleBox).draw(ci, r.grow(-1.5))
		return
	if i == selected or b.has_focus() or b.is_hovered():
		b.draw_rect(r, UIPalette.ACCENT)  # The ring (selected / focus / hover).
	b.draw_rect(r.grow(-1), UIPalette.TEXT_ON_LIGHT)  # A dark rim: a white sample still shows on a light panel.
	b.draw_rect(r.grow(-2), colors[i])
