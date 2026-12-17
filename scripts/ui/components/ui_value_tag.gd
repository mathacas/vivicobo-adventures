@tool
class_name UIValueTag
extends PanelContainer
## Small tag near the mouse with the name and value of a control: "Strength 2.0". Box = the
## tooltip's ("popup" skin piece, TooltipPanel), text = Tiny5 8 (white name, yellow value).
## Used while PEEKING (right button held in the debug menu): the panels hide, the tag shows the
## LAST control touched and the wheel changes it one `step` per click (min / max respected).
## Sliders and steppers report themselves with UIValueTag.touched(self) when the player uses
## them (drag, type, wheel, - / +): that is the "last control touched".
## States: with a control (name + value, value in ACCENT) / empty (nothing touched yet: hidden).

## Last control the player changed (UISlider or UIStepper), shared by every tag.
static var last: Control = null

## Gap between the mouse and the tag (base px).
const MOUSE_GAP := Vector2i(6, 6)

var _name: Label
var _value: Label


func _init() -> void:
	theme = preload("res://assets/ui/ui_theme.tres")  # Placed anywhere (the HUD root has no theme).
	theme_type_variation = &"TooltipPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_name = Label.new()
	row.add_child(_name)
	_value = Label.new()
	_value.add_theme_color_override(&"font_color", UIPalette.ACCENT)
	row.add_child(_value)


## The player changed `control` (called by UISlider / UIStepper).
static func touched(control: Control) -> void:
	last = control


## The control the tag shows (null = none, or it was freed).
static func current() -> Control:
	return last if is_instance_valid(last) else null


## Shows `control` (null = the last one touched); hides when there is none.
func show_for(control: Control = null) -> void:
	var c := control if control else current()
	visible = c != null
	if c:
		_name.text = name_of(c)
		_value.text = value_text(c)
		reset_size()


## Puts the tag next to `mouse` (base px, whole pixels), kept inside the screen.
func place_at(mouse: Vector2) -> void:
	var screen := get_viewport_rect().size
	var p := (mouse + Vector2(MOUSE_GAP)).round()
	p.x = minf(p.x, screen.x - size.x)
	p.y = minf(p.y, screen.y - size.y)
	position = p.max(Vector2.ZERO)


## One `step` up (dir 1) or down (-1) on `control`, inside min..max. Returns true if it changed.
static func nudge(control: Control, dir: int) -> bool:
	var r := control as Range
	if r:
		var v := clampf(r.value + dir * r.step, r.min_value, r.max_value)
		if is_equal_approx(v, r.value):
			return false
		r.value = v
		if r is UISlider:
			r.call(&"_sync_field")
		return true
	var s := control as UIStepper
	if s:
		var before := s.value
		s.value = clampf(s.value + dir * s.step, s.min_value, s.max_value)
		return not is_equal_approx(before, s.value)
	return false


## The control's label: meta "label", else the Label right before it (or before its parent:
## a slider inside a row box), else its tooltip's first words.
static func name_of(control: Control) -> String:
	if control.has_meta(&"label"):
		return str(control.get_meta(&"label"))
	for n: Node in [control, control.get_parent()]:
		if n == null or n.get_parent() == null or n.get_index() == 0:
			continue
		var prev := n.get_parent().get_child(n.get_index() - 1) as Label
		if prev and prev.text != "":
			return prev.text
	return control.tooltip_text.get_slice(":", 0).get_slice("\n", 0).get_slice(" (", 0)


## The value as the control shows it (decimals from its step).
static func value_text(control: Control) -> String:
	var v := 0.0
	var step := 1.0
	if control is Range:
		v = (control as Range).value
		step = (control as Range).step
	elif control is UIStepper:
		v = (control as UIStepper).value
		step = (control as UIStepper).step
	var decimals := 0 if step >= 1.0 or step <= 0.0 else clampi(ceili(-log(step) / log(10.0) - 0.0001), 1, 3)
	return String.num(v, decimals) if decimals > 0 else str(int(round(v)))
