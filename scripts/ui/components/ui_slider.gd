@tool
class_name UISlider
extends Range
## Slider of the design system: a short track (skin pieces "slider_track", "slider_fill",
## "grabber_*") plus a small field on the right to TYPE the exact value. It is a Range, so use
## min_value / max_value / step / value and the value_changed signal as usual.
##   - Drag or click the track: sets the value.
##   - Hold Shift while dragging: fine adjustment (10x slower).
##   - Mouse wheel over it: 5% of the range (Shift: one `step`).
##   - Type in the field + Enter (or click away): exact value (clamped to min..max; with the
##     Range's `allow_greater` on, a typed value ABOVE max is kept: the grabber stays at the end).
##     Drag, wheel and arrows never pass max; the − + do, with allow_greater / allow_lesser.

## Show the number field on the right.
@export var show_field := true:
	set(value):
		show_field = value
		_layout()
## Width of the number field (base px).
@export_range(0, 60, 1) var field_width := 22:
	set(value):
		field_width = value
		_layout()
## Width of the track (base px). The slider keeps this size unless its container stretches it.
@export_range(16, 200, 1) var track_width := 30:
	set(value):
		track_width = value
		_layout()
## Decimals shown in the field (-1 = from `step`).
@export_range(-1, 4) var decimals := -1:
	set(value):
		decimals = value
		_sync_field()

## − + buttons after the field (UIStepButtons: 9x9 skin buttons, mini icons): one `step` per
## click. In an FX panel: whole-step sliders and one marked fine nudge per block (UIFxBlock).
@export var step_buttons := false:
	set(value):
		step_buttons = value
		_layout()
## Keeps the − + slot even without buttons (FX panel rows: values line up from row to row).
@export var reserve_steps := false:
	set(value):
		reserve_steps = value
		_layout()

## Off = no track: just the field and the − + (a "stepper" with a typed value, e.g. the masks'
## Width / Height in an FX block: pixel precision, and the free track room holds the lock). The
## room stays (track_width), so the field still lines up with the sliders above and below.
@export var show_track := true:
	set(value):
		show_track = value
		queue_redraw()

## Off = shown grayed out, ignores the mouse, the field is read-only.
@export var editable := true:
	set(value):
		editable = value
		if _field:
			_field.editable = value
		_sync_steps()
		queue_redraw()

const GAP := UIPalette.SPACE_M
## Height: the small number field (5 px caps + its margins, UIFieldSmall).
const HEIGHT := 9


var _field: LineEdit
var _dragging := false
var _drag_from_x := 0.0
var _drag_from_value := 0.0
var _hover := false
var _steps: UIStepButtons


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	step = 0.01
	max_value = 1.0
	_field = LineEdit.new()
	_field.theme_type_variation = &"UIFieldSmall"
	_field.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_field.select_all_on_focus = true
	_field.context_menu_enabled = false
	_field.text_submitted.connect(func(t: String) -> void:
		_apply_text(t)
		_field.release_focus())
	_field.focus_exited.connect(func() -> void: _apply_text(_field.text))
	add_child(_field, false, Node.INTERNAL_MODE_FRONT)
	_steps = UIStepButtons.new()
	_steps.stepped.connect(func(dir: int) -> void:
		UIValueTag.touched(self)
		value += dir * step)  # The Range clamps it, unless allow_lesser / allow_greater.
	add_child(_steps, false, Node.INTERNAL_MODE_FRONT)
	_field.expand_to_text_length = false
	_field.custom_minimum_size = Vector2.ZERO
	value_changed.connect(func(_v: float) -> void:
		_sync_field()
		_sync_steps()
		queue_redraw())
	changed.connect(func() -> void:
		_sync_field()
		_layout()
		queue_redraw())
	mouse_entered.connect(func() -> void:
		_hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		queue_redraw())


func _ready() -> void:
	UISkin.watch(self)
	_layout()
	_sync_field()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	if _field == null:
		return
	var fw := _field_w() if show_field else 0
	custom_minimum_size = Vector2(track_width + (fw + GAP if show_field else 0) + _steps_w(), HEIGHT)
	_field.visible = show_field
	_field.position = Vector2(size.x - _steps_w() - fw, 0)
	_field.size = Vector2(fw, HEIGHT)
	_steps.visible = step_buttons
	_steps.position = Vector2(size.x - UIStepButtons.width(), 0)
	_steps.size = Vector2(UIStepButtons.width(), maxi(HEIGHT, UIStepButtons.side()))
	_sync_steps()
	queue_redraw()


## Field width: at least `field_width`, and wide enough for the longest value (min or max with
## its decimals) plus the field's own margins.
func _field_w(at_least := -1) -> int:
	if at_least < 0:
		at_least = field_width
	var font := _field.get_theme_font(&"font")
	var fs := _field.get_theme_font_size(&"font_size")
	var need := 0.0
	if font:
		for v in [min_value, max_value]:
			need = maxf(need, font.get_string_size(("%." + str(_digits()) + "f") % v, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var box := _field.get_theme_stylebox(&"normal")
	var margins := box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT) if box else UIPalette.PAD_M * 2.0
	# Never smaller than what the LineEdit itself demands (else it overflows the slider).
	return maxi(maxi(at_least, ceili(need + margins + UIPalette.SPACE_XS)), ceili(_field.get_combined_minimum_size().x))


## Right end of the track room (local x): where the field's gap starts.
func track_end() -> float:
	return _track_rect().end.x


## Track area (screen px) inside the control.
func _track_rect() -> Rect2:
	var w := size.x - (_field_w() + GAP if show_field else 0) - _steps_w()
	var th := UISkin.size_of("slider_track").y  # The skin track's height.
	return Rect2(0, floorf((size.y - th) / 2.0), maxf(w, UIPalette.SPACE_XL), th)


func _ratio() -> float:
	if is_equal_approx(max_value, min_value):
		return 0.0
	return clampf((value - min_value) / (max_value - min_value), 0.0, 1.0)


func _draw() -> void:
	if not show_track:
		return
	var t := _track_rect()
	var grab := UISkin.size_of("grabber_normal")
	# The knob travels inside the track: its center from left+half to right-half.
	var travel := t.size.x - grab.x
	var gx := roundf(t.position.x + travel * _ratio())
	UISkin.draw_nine(self, "slider_track", t)
	var fill_w := gx + grab.x / 2.0 - t.position.x
	if fill_w > UISkin.margins("slider_fill").x * 2 * UISkin.SCALE:  # Room for its two ends.
		# A skin: a disabled slider's fill goes grey (a red bar read as "on"). Pixel: as drawn.
		var tint := UIPalette.TEXT_DISABLED if UISkin.flat and not editable else Color.WHITE
		UISkin.draw_nine(self, "slider_fill", Rect2(t.position, Vector2(fill_w, t.size.y)), tint)
	var piece := "grabber_disabled" if not editable else ("grabber_hover" if _hover or _dragging else "grabber_normal")
	var gy := floorf((size.y - grab.y) / 2.0)
	if UISkin.flat:  # A skin: the knob's centre ON the track's centre (whole-px floors of two
		gy = t.get_center().y - grab.y / 2.0  # different heights left it half a px off).
	UISkin.draw_piece(self, piece, Vector2(gx, gy))


func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	# Keyboard / gamepad: the UIFocusCursor adjusts it (adjust mode, planos/ui-navegacao.md, 2);
	# the slider itself never eats the arrows, so they move the focus when not adjusting.
	var mb := event as InputEventMouseButton
	if mb:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and show_track and _track_rect().grow(UIPalette.SPACE_M).has_point(mb.position):
				UIValueTag.touched(self)
				_dragging = true
				_drag_from_x = mb.position.x
				_drag_from_value = value
				if not mb.shift_pressed:
					_set_from_x(mb.position.x)
				accept_event()
			elif not mb.pressed and _dragging:
				_dragging = false
				queue_redraw()
				accept_event()
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var dir := 1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			# Wheel: 5% of the range; with Shift: one `step` (the finest the Range allows).
			UIValueTag.touched(self)
			var coarse := maxf((max_value - min_value) / 20.0, step)
			var fine := step if step > 0.0 else (max_value - min_value) / 100.0
			value = _stepped(value + dir * (fine if mb.shift_pressed else coarse))
			accept_event()
	var mm := event as InputEventMouseMotion
	if mm and _dragging:
		if mm.shift_pressed:
			# Fine: 10x slower, relative to where the drag (or Shift) started.
			var per_px := (max_value - min_value) / maxf(_track_rect().size.x, 1.0)
			value = _drag_from_value + (mm.position.x - _drag_from_x) * per_px / 10.0
		else:
			_set_from_x(mm.position.x)
			_drag_from_x = mm.position.x
			_drag_from_value = value
		accept_event()


func _set_from_x(x: float) -> void:
	var t := _track_rect()
	var grab_w := UISkin.size_of("grabber_normal").x
	var r := clampf((x - t.position.x - grab_w / 2.0) / maxf(t.size.x - grab_w, 1.0), 0.0, 1.0)
	value = min_value + r * (max_value - min_value)


func _digits() -> int:
	if decimals >= 0:
		return decimals
	if step <= 0.0 or step >= 1.0:
		return 0 if step >= 1.0 else 2
	return clampi(ceili(-log(step) / log(10.0) - 0.0001), 0, 4)


func _sync_field() -> void:
	if _field and not _field.has_focus():
		_field.text = ("%." + str(_digits()) + "f") % value


## Wheel / arrow result: never past max (only typing passes it, with allow_greater); a value
## already above max steps down from where it is.
func _stepped(v: float) -> float:
	return v if v <= max_value or v < value else maxf(value, max_value)


func _apply_text(t: String) -> void:
	var s := t.strip_edges().replace(",", ".")
	if s.is_valid_float():
		UIValueTag.touched(self)
		var v := s.to_float()
		if not allow_lesser:
			v = maxf(v, min_value)
		if not allow_greater:
			v = minf(v, max_value)
		value = v
	_sync_field()


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)


## Width of the − + slot (gap + UIStepButtons), 0 without buttons and without `reserve_steps`.
func _steps_w() -> int:
	return GAP + UIStepButtons.width() if step_buttons or reserve_steps else 0


## The − + follow the range (gray at an end, unless allow_lesser / allow_greater: then they pass it) and `editable`.
func _sync_steps() -> void:
	if _steps:
		_steps.disabled = not editable
		_steps.minus_disabled = value <= min_value and not allow_lesser
		_steps.plus_disabled = value >= max_value and not allow_greater


## Field width this slider needs for its longest value (UIFxBlock gives every slider of a panel
## the widest one, so the values line up).
func needed_field_width() -> int:
	return _field_w(0)
