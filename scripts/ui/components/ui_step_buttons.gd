@tool
class_name UIStepButtons
extends Control
## The − + pair of a value: two small 9x9 buttons (skin pieces "button_*") with the MINI 5x5
## icons in the middle, 1 px apart. States per button: normal, hover, pressed, disabled (the −
## grays at the minimum, the + at the maximum). One click = one step (`stepped(-1 / 1)`).
## Used by UISlider (`step_buttons`) and UIStepper; in an FX panel it sits in the fixed slot after
## the value (docs/design-system.md, "Layout de painel").

signal stepped(dir: int)

## Side of each button (base px).
const BUTTON := 9
## Between the two buttons.
const GAP := 1
## Width of the pair = the fixed − + slot of an FX panel row.
const WIDTH := BUTTON * 2 + GAP


## Side of each button now: BUTTON, or the active skin's (rule 79, UISkin.skin_size "step_button").
static func side() -> int:
	var s := UISkin.skin_size("step_button")
	return int(s.y) if s != Vector2.ZERO else BUTTON


## Width of the pair now (= WIDTH in pixel).
static func width() -> int:
	return side() * 2 + GAP


## Grays both buttons (and ignores the mouse).
@export var disabled := false:
	set(value):
		disabled = value
		queue_redraw()
## Grays only the − (at the minimum).
@export var minus_disabled := false:
	set(value):
		minus_disabled = value
		queue_redraw()
## Grays only the + (at the maximum).
@export var plus_disabled := false:
	set(value):
		plus_disabled = value
		queue_redraw()

var _hover := 0  # -1 minus, 1 plus, 0 none
var _down := 0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(width(), side())
	mouse_exited.connect(func() -> void:
		_hover = 0
		_down = 0
		queue_redraw())


func _ready() -> void:
	UISkin.watch(self)


## Rect of the − (dir -1) or + (dir 1) button.
func button_rect(dir: int) -> Rect2:
	var b := side()
	var y := floorf((size.y - b) / 2.0)
	return Rect2(0 if dir < 0 else b + GAP, y, b, b)


func is_enabled(dir: int) -> bool:
	return not disabled and not (minus_disabled if dir < 0 else plus_disabled)


## Which button `pos` is on (-1 / 1), 0 = none.
func button_at(pos: Vector2) -> int:
	for dir in [-1, 1]:
		if button_rect(dir).has_point(pos):
			return dir
	return 0


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm:
		var h := button_at(mm.position)
		if h != _hover:
			_hover = h
			queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var dir := button_at(mb.position)
	if mb.pressed:
		_down = dir if dir != 0 and is_enabled(dir) else 0
		if _down != 0:
			stepped.emit(_down)
	else:
		_down = 0
	queue_redraw()
	accept_event()


func _draw() -> void:
	for dir in [-1, 1]:
		var r := button_rect(dir)
		var on := is_enabled(dir)
		var piece := "button_disabled"
		if on:
			piece = "button_pressed" if _down == dir else ("button_hover" if _hover == dir else "button_normal")
		if UISkin.flat:  # A skin (rule 79): a flat round chip (no raised button next to the field) and
			# the − + drawn as lines, sharp at any scale.
			if on:
				var fill := UIPalette.SURFACE_RAISED.darkened(0.08 if _down == dir else (0.04 if _hover == dir else 0.0))
				var chip: StyleBox = UISkin.flat.call(&"box", fill, Color(0, 0, 0, 0), 0, 99)
				chip.draw(get_canvas_item(), r)
			var c2 := UIPalette.TEXT if on else UIPalette.TEXT_DISABLED
			if on and _hover == dir:
				c2 = UIPalette.ACCENT
			var mid := r.get_center() + Vector2(0, 0.5 if _down == dir and on else 0.0)
			var arm := r.size.x * 0.24
			var w := maxf(1.0, r.size.x * 0.13)
			draw_line(mid - Vector2(arm, 0), mid + Vector2(arm, 0), c2, w, true)
			if dir > 0:
				draw_line(mid - Vector2(0, arm), mid + Vector2(0, arm), c2, w, true)
			continue
		UISkin.draw_nine(self, piece, r)
		var icon := UIIcon.Icon.ZOOM_OUT if dir < 0 else UIIcon.Icon.ZOOM_IN
		var mini := UIIcon.has_mini()
		var src := UIIcon.region(icon, not mini, mini)
		# Mini in the middle of the face (the skin button's bottom px is its rim); pressed = 1 px down.
		var at := r.position + ((r.size - src.size) / 2.0).floor() + Vector2(0, 1 if _down == dir and on else 0)
		var c := UIPalette.TEXT if on else UIPalette.TEXT_DISABLED
		if on and _hover == dir:
			c = UIPalette.HOVER
		draw_texture_rect_region(load(UIIcon.SHEET), Rect2(at - Vector2(0, 1), src.size), src, c)


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
