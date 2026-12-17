@tool
class_name UIStepper
extends HBoxContainer
## Number with − + buttons and no track: "Clouds [1.0x] [−][+]". Only where dragging gets in the
## way (the CRT Curvature bends the UI under the mouse). Same pieces as the slider: the value in a
## small field box (UIFieldSmall) and the UIStepButtons pair (9x9, mini icons). In an FX panel
## the block sets `lead_width` / `value_width` so its value and buttons line up with the sliders.

signal value_changed(value: float)

## Text before the value (empty = none; an FX block puts the name in its label column instead).
@export var text := "":
	set(value):
		text = value
		if _label:
			_label.text = text
			_label.visible = not text.is_empty()
@export var min_value := 0.0:
	set(v):
		min_value = v
		_refresh()
@export var max_value := 4.0:
	set(v):
		max_value = v
		_refresh()
@export var step := 0.5
@export var value := 1.0:
	set(v):
		v = clampf(snappedf(v, step) if step > 0.0 else v, min_value, max_value)
		var changed := not is_equal_approx(v, value)
		value = v
		_refresh()
		if changed and is_node_ready() and not Engine.is_editor_hint():
			value_changed.emit(value)
## How the value is shown (String.format with {v}).
@export var format := "{v}x":
	set(v):
		format = v
		_refresh()
## Decimals shown.
@export_range(0, 3) var decimals := 1:
	set(v):
		decimals = v
		_refresh()
## Off = grayed, the buttons ignore the mouse.
@export var editable := true:
	set(v):
		editable = v
		_refresh()
## Empty space before the value (FX block: the sliders' track + gap, so the values line up).
@export_range(0, 200, 1) var lead_width := 0:
	set(v):
		lead_width = v
		_refresh()
## Width of the value box (0 = the widest value).
@export_range(0, 60, 1) var value_width := 0:
	set(v):
		value_width = v
		_refresh()

## Height of the value box and buttons (= UISlider.HEIGHT).
const HEIGHT := 9

var _label: Label
var _lead: Control
var _value_box: Control
var _buttons: UIStepButtons


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	_label = Label.new()
	_lead = Control.new()
	_lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_value_box = Control.new()
	_value_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_value_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_value_box.set_meta(&"value_box", true)
	_value_box.theme_type_variation = &"UIFieldSmall"  # Its look and colors: the slider's field.
	_value_box.draw.connect(_draw_value)
	_buttons = UIStepButtons.new()
	for node in [_label, _lead, _value_box, _buttons]:
		add_child(node, false, Node.INTERNAL_MODE_FRONT)
	_buttons.stepped.connect(func(dir: int) -> void:
		UIValueTag.touched(self)
		value += dir * step)


func _ready() -> void:
	text = text
	_refresh()


func _num(v: float) -> String:
	return ("%." + str(decimals) + "f") % v


func _box_style() -> StyleBox:
	return _value_box.get_theme_stylebox(&"normal")


func _font() -> Font:
	return _value_box.get_theme_font(&"font")


func _font_size() -> int:
	return _value_box.get_theme_font_size(&"font_size")


func _refresh() -> void:
	if _value_box == null:
		return
	_lead.custom_minimum_size.x = maxi(lead_width - UIPalette.SPACE_M, 0)
	_lead.visible = lead_width > 0
	var w := value_width
	if w <= 0:
		# Wide enough for the longest value, so the buttons never jump.
		var font := _font()
		var box := _box_style()
		var need := 0.0
		if font:
			for v in [min_value, max_value]:
				need = maxf(need, font.get_string_size(format.format({v = _num(v)}), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x)
		w = ceili(need + (box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT) if box else UIPalette.PAD_M * 2.0) + UIPalette.SPACE_XS)
	_value_box.custom_minimum_size = Vector2(w, HEIGHT)
	_buttons.disabled = not editable
	_buttons.minus_disabled = value <= min_value
	_buttons.plus_disabled = value >= max_value
	_value_box.queue_redraw()


## The value in a field box, right-aligned like the slider's field.
func _draw_value() -> void:
	var r := Rect2(Vector2.ZERO, _value_box.size)
	var box := _box_style()
	if box:
		_value_box.draw_style_box(box, r)
	var font := _font()
	if font == null:
		return
	var fs := _font_size()
	var t := format.format({v = _num(value)})
	var right := box.get_margin(SIDE_RIGHT) if box else float(UIPalette.PAD_M)
	var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var caps: int = UIFonts.spec(UIPalette.SMALL_FONT)[3]
	var baseline := Vector2(r.size.x - right - tw, floorf((r.size.y - caps) / 2.0) + caps)
	var col := _value_box.get_theme_color(&"font_color") if editable else UIPalette.TEXT_DISABLED
	_value_box.draw_string(font, baseline.round(), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
