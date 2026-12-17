@tool
class_name UIToggleSwitch
extends Button
## ON/OFF switch: optional text on the left, the switch on the right. Its look comes from the UI
## skin sheet (UISkin: toggle_off / toggle_on / toggle_disabled tracks + knob_* that slides from
## left = OFF to right = ON). Use `button_pressed` for the state and the `toggled(on)` signal.
## To change it from code WITHOUT the signal: set_pressed_no_signal(on) (the knob jumps).
## With `thumbnail`: a small picture before the text (toggle with thumbnail: a party member's head
## in the Party panel), drawn as is in whole pixels, centered on the row; disabled = dimmed.

## Seconds the knob takes to slide (0 = jumps).
@export_range(0.0, 0.5, 0.01) var slide_time := 0.08
## Small picture before the text (art px, drawn 1:1). Empty = text only.
@export var thumbnail: Texture2D:
	set(value):
		thumbnail = value
		_reserve_thumbnail()

## 0 = knob on the left (OFF), 1 = right (ON).
var _knob := 0.0
var _tween: Tween


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	theme_type_variation = &"UIToggle"
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Without text the switch alone must fit.
	custom_minimum_size = track_size()


func _ready() -> void:
	_reserve_thumbnail()
	_knob = 1.0 if button_pressed else 0.0
	UISkin.watch(self)
	toggled.connect(_on_toggled)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _on_toggled(on: bool) -> void:
	if _tween:
		_tween.kill()
	if slide_time <= 0.0 or not is_inside_tree():
		_knob = 1.0 if on else 0.0
		queue_redraw()
		return
	_tween = create_tween()
	_tween.tween_method(_set_knob, _knob, 1.0 if on else 0.0, slide_time)


func _set_knob(value: float) -> void:
	_knob = value
	queue_redraw()


## The track's size: the pixel TOGGLE_SIZE, or the skin's (UISkin.size_of).
static func track_size() -> Vector2:
	return UISkin.size_of("toggle_off")


## Where the focus ring goes (global): the track itself for a switch without text (its button box
## is wider than the track: the ring did not hug it), else the whole control.
func focus_rect() -> Rect2:
	if UISkin.flat == null or text != "" or thumbnail != null:  # Pixel: the box, as always.
		return get_global_rect()
	var s := track_size()
	var box := get_theme_stylebox(&"normal")
	var text_top := box.get_margin(SIDE_TOP) if box else 0.0
	var text_bottom := size.y - (box.get_margin(SIDE_BOTTOM) if box else 0.0)
	var origin := Vector2(floorf(size.x - s.x), floorf((text_top + text_bottom - s.y) / 2.0))
	return get_global_transform() * Rect2(origin, s)


func _draw() -> void:
	# State changed without the signal (set_pressed_no_signal): jump there.
	var goal := 1.0 if button_pressed else 0.0
	if not (_tween and _tween.is_running()) and _knob != goal:
		_knob = goal
	var s := track_size()
	# Centered on the TEXT (the content box, where the trimmed font puts its capitals), not on
	# the whole button: the bottom margin is bigger (lip).
	var box := get_theme_stylebox(&"normal")
	var text_top := box.get_margin(SIDE_TOP) if box else 0.0
	var text_bottom := size.y - (box.get_margin(SIDE_BOTTOM) if box else 0.0)
	var origin := Vector2(floorf(size.x - s.x), floorf((text_top + text_bottom - s.y) / 2.0))
	var track := "toggle_disabled" if disabled else ("toggle_on" if _knob >= 0.5 else "toggle_off")
	var knob := "knob_disabled" if disabled else ("knob_hover" if is_hovered() else "knob_normal")
	if UISkin.flat:
		# A skin (rule 79): its own track / knob sizes; a disabled switch still shows on / off.
		if disabled:
			track = "toggle_on_disabled" if _knob >= 0.5 else "toggle_off_disabled"
		UISkin.draw_piece(self, track, origin)
		var ks := UISkin.size_of(knob)
		var inset := floorf((s.y - ks.y) / 2.0)
		UISkin.draw_piece(self, knob, origin + Vector2(lerpf(inset, s.x - ks.x - inset, _knob), inset))
	else:
		UISkin.draw_piece(self, track, origin)
		# Knob x in art px, moved in whole art pixels (stays on the pixel grid while sliding).
		var kx := roundf(lerpf(UISkin.KNOB_OFF_X, UISkin.KNOB_ON_X, _knob))
		UISkin.draw_piece(self, knob, origin + Vector2(kx, UISkin.KNOB_Y) * UISkin.SCALE)
	if thumbnail:
		draw_texture(thumbnail, thumbnail_position(), UIPalette.TEXT_MUTED if disabled else Color.WHITE)


## The Button lays out a blank 1-px-tall icon as wide as the thumbnail (room + h_separation
## before the text, never the margins' height); the row is at least the thumbnail's height;
## _draw puts the real picture there on whole pixels.
func _reserve_thumbnail() -> void:
	var h := int(track_size().y)
	if thumbnail == null:
		icon = null
	else:
		var s := Vector2i(thumbnail.get_size())
		h = maxi(h, s.y)
		if icon == null or int(icon.get_width()) != s.x:
			icon = ImageTexture.create_from_image(Image.create_empty(maxi(s.x, 1), 1, false, Image.FORMAT_RGBA8))
	custom_minimum_size.y = h
	queue_redraw()


## Top-left of the thumbnail (whole pixels): at the content's left edge, centered on the height.
func thumbnail_position() -> Vector2:
	var box := get_theme_stylebox(&"normal")
	var left := box.get_margin(SIDE_LEFT) if box else 0.0
	return Vector2(floorf(left), floorf((size.y - thumbnail.get_size().y) / 2.0))


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
