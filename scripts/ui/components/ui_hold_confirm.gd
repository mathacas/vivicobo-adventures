@tool
class_name UIHoldConfirm
extends Control
## HOLD TO CONFIRM on any button: add it as a CHILD of a BaseButton (it fills the button and
## ignores the mouse). Hold the click (or Enter / Space / A with the button focused) and the
## button fills, pixel by pixel (planos/hold-confirm-v2.md):
##   FILL (text button, default): the button's own skin piece is drawn again RECOLORED in the
##        fill color (outline kept, light line and lip = the Paleta Vivi ramp neighbors), cut at
##        the fill's edge, BEHIND the text; the part of the text over it turns fill_text_color.
##   BAR  (text button, optional): a 1 px bar under the text.
##   RING (square single-key button, AUTO): a stroke around it, clockwise from the top middle.
## While held the button underneath darkens `darken` ramp steps. Full = `confirmed` + the "ok":
## it STAYS in ok_color with a check for OK_TIME (no blinking), then back. Let go early, leave the
## button with the pointer, lose the focus, B / Esc or the button turning disabled = canceled
## (drains, nothing emitted). A quick tap emits `tapped` (the save bar answers "Hold to save").
## Two axes: `style` = the ACTION's role and colors (Save / Accept / Delete, theme types
## UIHoldSave / UIHoldAccept / UIHoldDelete, each with its hold time); the ring's geometry is the
## theme type UIHoldKey (stroke, side; with style Save the ring also takes Key's colors, a Delete
## square gets a red ring). Tune it all in the Theme Lab (scenes/test/theme_lab.tscn).
## The owner listens to `confirmed` INSTEAD of the button's `pressed`.
## ARM LOCK (destructive actions; DS rule "a destructive button is born disabled"): with `arm_time`
## > 0 the button stays DISABLED that long every time it shows up (or `arm()` is called), with the
## UIDestructiveButton's countdown bar emptying under the text; then it can be held. An owner that
## also disables the button itself keeps `disabled = <its reason> or arming()` and listens to
## `armed` to sync again. `arm()` on a button the owner already disabled does nothing.
## Counts in real time (works paused or in slow motion). Knows nothing about what it confirms.
## Whoever presses the button by code must emit `button_down` AND `button_up`, not just `pressed`.

## Full: emitted once per hold (let go and hold again to repeat).
signal confirmed
## Let go before TAP_TIME: a tap, not a hold.
signal tapped
## A hold that started stopped before filling (not a tap).
signal canceled
## The arm lock ended: the button is enabled again and can be held.
signal armed

enum Shape { AUTO, BAR, RING, FILL }
enum Style { SAVE, ACCEPT, DELETE }
## Where the ring's stroke sits against the button's edge.
enum Side { OUT, CENTER, IN }

## A release before this many seconds is a tap.
const TAP_TIME := 0.15
## Seconds the fill takes to drain after a cancel.
const DRAIN_TIME := 0.12
## The tap's "hiccup": this many px of fill, this long.
const HICCUP_PX := 2
const HICCUP_TIME := 0.12
## Seconds the "ok" stays (ok color + check), then the button is back.
const OK_TIME := 0.6
## Bar inset from the button's sides and its height above the bottom (same slot as the
## UIDestructiveButton's countdown bar).
const BAR_INSET := 2
const BAR_FROM_BOTTOM := 4
## Shake (theme shake_from / shake_px, Delete only by default): sides it changes per second.
const SHAKE_HZ := 30
## AUTO picks the ring for a text-less button at most this much wider than tall (ratio).
const SQUARE_RATIO := 1.25
## Theme types: one per Style, and the ring's.
const TYPES: Array[StringName] = [&"UIHoldSave", &"UIHoldAccept", &"UIHoldDelete"]
const KEY_TYPE := &"UIHoldKey"
## The looks when the theme has none (the theme's own come from build_theme.gd).
static var FALLBACK := {
	&"UIHoldSave": {fill_color = UIPalette.ACCENT, fill_text_color = UIPalette.ON_ACCENT, ok_color = UIPalette.SUCCESS,
		text_shape = 0, darken = 1, hold_ms = 600},
	&"UIHoldAccept": {fill_color = UIPalette.SUCCESS, fill_text_color = UIPalette.TEXT, ok_color = UIPalette.SUCCESS,
		text_shape = 0, darken = 1, hold_ms = 800},
	&"UIHoldDelete": {fill_color = UIPalette.DANGER, fill_text_color = UIPalette.TEXT, ok_color = UIPalette.DANGER,
		text_shape = 0, darken = 1, hold_ms = 900, ease_out = 50, shake_from = 70, shake_px = 2},
	&"UIHoldKey": {fill_color = UIPalette.ACCENT, ok_color = UIPalette.SUCCESS, stroke = 2, stroke_side = 2, darken = 1},
}

## The action's role: its colors and hold time (theme UIHoldSave / UIHoldAccept / UIHoldDelete).
@export var style := Style.SAVE:
	set(value):
		style = value
		_queue_refresh()
## Seconds to hold; -1 = the style's (Save 0.6, Accept 0.8, Delete 1.0). 0 = a plain click
## (`confirmed` on the button's `pressed`).
@export_range(-1.0, 3.0, 0.05) var hold_time := -1.0
## AUTO: RING on a text-less, nearly square button, else the style's text_shape (FILL or BAR).
@export var shape := Shape.AUTO:
	set(value):
		shape = value
		_queue_refresh()
## Seconds the button stays locked (disabled, countdown bar) each time it shows up; 0 = no lock.
## Destructive actions use it (the tool Delete: UIPresetBar.DELETE_ARM).
@export_range(0.0, 10.0, 0.1) var arm_time := 0.0
## Also lock again whenever the button is shown again (the panel reopens).
@export var rearm_on_show := true
## Showcase preview of the fill (-1 = off). 0..1 = the fill frozen there, 2 = the "ok".
@export_range(-1.0, 2.0, 0.05) var preview := -1.0:
	set(value):
		preview = value
		_queue_refresh()

enum State { IDLE, HOLDING, DRAINING, HICCUP, OK }

var state := State.IDLE
var _button: BaseButton
var _base: Control          # Child of the BUTTON, behind its text: its box (darkened while held).
var _fill: Control          # Child of the BUTTON, behind its text: the recolored box, cut at the fill.
var _clip: Control          # Over the text: the copy of the text in fill_text_color, cut at the fill.
var _clone: Button
var _start := 0.0           # When the hold (or drain / ok / hiccup) started (seconds, _now()).
var _drain_from := 0.0      # Progress when the drain started.
var _done := false          # Confirmed in this hold: wait for the release.
var _by_mouse := false      # The hold started with the mouse (leaving the button cancels).
var _fake := 0.0            # advance() adds here (tests).
# The button's own font colors / boxes, put aside while ours stand in (null = had no override).
var _saved_fonts := {}
var _saved_boxes := {}
var _our_boxes := {}
var _tints := {}            # [box id, color] -> recolored copy of the box.
var _ring_cache := {}      # The last ring worked out (key: art, stroke).
var _mask_cache := {}      # The last art mask (key: piece, size).
var _applying := false      # Our own overrides are going on (their theme_changed is ours).
var _refresh_queued := false
var _check_color := UIPalette.TEXT
var _min_x_before := 0.0
var _locked_width := false
var _arming := false        # The arm lock is on (we disabled the button).
var _arm_until := 0.0       # When it ends (_now()).

const _FONT_COLORS: Array[StringName] = [&"font_color", &"font_hover_color", &"font_pressed_color",
		&"font_hover_pressed_color", &"font_focus_color", &"font_disabled_color"]
## Draw modes of BaseButton -> the box and the font color Button draws in that mode.
const _MODE_BOX: Array[StringName] = [&"normal", &"pressed", &"hover", &"disabled", &"hover_pressed"]
const _MODE_FONT: Array[StringName] = [&"font_color", &"font_pressed_color", &"font_hover_color",
		&"font_disabled_color", &"font_hover_pressed_color"]
const _BOXES: Array[StringName] = [&"normal", &"pressed", &"hover", &"disabled", &"hover_pressed", &"focus"]
const _TINT_CAP := 32


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	_clip = Control.new()
	_clip.name = "FillText"
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents = true
	_clip.visible = false
	add_child(_clip, false, Node.INTERNAL_MODE_FRONT)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PARENTED:
			_attach(get_parent() as BaseButton)
		NOTIFICATION_UNPARENTED:
			_attach(null)
		NOTIFICATION_THEME_CHANGED:
			_tints.clear()
			_queue_refresh()


func _ready() -> void:
	# After the button's own _ready (children are ready first): a UIVariantButton sets its boxes there.
	_queue_refresh()
	arm()


# --- Arm lock ---

## Locks the button for `arm_time` seconds (again, if it was already locked). Does nothing without
## arm_time, in the editor, or on a button its owner disabled.
func arm() -> void:
	if arm_time <= 0.0 or Engine.is_editor_hint() or _button == null:
		return
	if _button.disabled and not _arming:
		return
	cancel()
	_arming = true
	_arm_until = _now() + arm_time
	_button.disabled = true
	set_process(true)
	queue_redraw()


## Ends the lock without enabling the button nor emitting `armed` (the owner disabled it anyway).
func disarm() -> void:
	if not _arming:
		return
	_arming = false
	set_process(state != State.IDLE)
	queue_redraw()


## The arm lock is on.
func arming() -> bool:
	return _arming


## Seconds still locked (0 = free).
func arm_left() -> float:
	return maxf(_arm_until - _now(), 0.0) if _arming else 0.0


func _on_visibility_changed() -> void:
	if rearm_on_show and _button.is_visible_in_tree():
		arm()


func _tick_arm() -> void:
	if not _arming:
		return
	if _now() >= _arm_until:
		_arming = false
		if _button:
			_button.disabled = false
		armed.emit()
		if state == State.IDLE:
			set_process(false)
	queue_redraw()


func _attach(b: BaseButton) -> void:
	if _button and is_instance_valid(_button):
		_restore()
		if _button.theme_changed.is_connected(_on_button_theme_changed):
			_button.theme_changed.disconnect(_on_button_theme_changed)
		for pair: Array in _links():
			if (pair[0] as Signal).is_connected(pair[1]):
				(pair[0] as Signal).disconnect(pair[1])
	for layer: Variant in [_base, _fill, _clone]:
		if is_instance_valid(layer):
			(layer as Node).queue_free()
	_base = null
	_fill = null
	_clone = null
	_button = b
	if b == null or Engine.is_editor_hint():
		return
	_base = _layer(b, "HoldBase", _draw_base, false)
	_fill = _layer(b, "HoldFill", _draw_fill, true)
	for pair: Array in _links():
		(pair[0] as Signal).connect(pair[1])
	b.theme_changed.connect(_on_button_theme_changed)


## A layer drawn BEHIND the button's text (show_behind_parent), full size of the button.
func _layer(b: BaseButton, layer_name: String, painter: Callable, clip: bool) -> Control:
	var c := Control.new()
	c.name = layer_name
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.show_behind_parent = true
	c.clip_contents = clip
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.draw.connect(painter)
	b.add_child(c, false, Node.INTERNAL_MODE_FRONT)
	return c


func _links() -> Array:
	return [[_button.button_down, _on_down], [_button.button_up, _on_up], [_button.pressed, _on_pressed],
			[_button.mouse_exited, _on_mouse_exited], [_button.focus_exited, _on_focus_exited],
			[_button.visibility_changed, _on_visibility_changed]]


## Someone changed the button's look (its variant re-applied its boxes): put ours back.
func _on_button_theme_changed() -> void:
	_tints.clear()
	_queue_refresh()


## One refresh per frame, whatever asked for it (our own overrides do not ask again).
func _queue_refresh() -> void:
	if _applying or _refresh_queued:
		return
	_refresh_queued = true
	_queued_refresh.call_deferred()


func _queued_refresh() -> void:
	_refresh_queued = false
	_refresh_look()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0 + _fake


## Moves the clock forward by `seconds` (tests: no waiting for real time).
func advance(seconds: float) -> void:
	_fake += seconds
	_tick()


# --- The look (theme) ---

## The theme type of the action's role.
func role_type() -> StringName:
	return TYPES[style]


## The type the colors come from: the role's; the ring with style Save takes the Key's.
func color_type() -> StringName:
	return KEY_TYPE if resolved_shape() == Shape.RING and style == Style.SAVE else role_type()


## A color of `type` (theme first, then FALLBACK).
func look_color(key: StringName, type := &"") -> Color:
	var t := type if type != &"" else color_type()
	if has_theme_color(key, t):
		return get_theme_color(key, t)
	var f: Dictionary = FALLBACK.get(t, {})
	return f.get(key, FALLBACK[&"UIHoldSave"].get(key, UIPalette.TEXT))


## A number of `type` (theme first, then FALLBACK). Ring keys (stroke, stroke_side) are Key's.
func look_int(key: StringName, type := &"") -> int:
	var t := type
	if t == &"":
		t = KEY_TYPE if key in [&"stroke", &"stroke_side"] or (key == &"darken" and resolved_shape() == Shape.RING) else role_type()
	if has_theme_constant(key, t):
		return get_theme_constant(key, t)
	var f: Dictionary = FALLBACK.get(t, {})
	return f.get(key, 0)


## Seconds to hold now (the owner's, else the style's).
func effective_hold_time() -> float:
	return hold_time if hold_time >= 0.0 else look_int(&"hold_ms", role_type()) / 1000.0


## The shape AUTO resolves to for this button.
func resolved_shape() -> Shape:
	if shape != Shape.AUTO:
		return shape
	var b := _button if _button else get_parent() as BaseButton
	var no_text := b is Button and (b as Button).text.is_empty()
	var s := b.size if b else size
	var square := s.y > 0 and maxf(s.x, s.y) / minf(s.x, s.y) <= SQUARE_RATIO
	if (b is not Button or no_text) and square:
		return Shape.RING
	return Shape.BAR if look_int(&"text_shape", role_type()) == 1 else Shape.FILL


## The fill now, 0 to 1 (1 during the "ok"; the preview when idle). Eased by the style's
## ease_out (0 = linear; Delete slows down at the end); the time to confirm stays hold_ms.
func progress() -> float:
	match state:
		State.HOLDING:
			return 1.0 if _done else eased(hold_ratio())
		State.DRAINING:
			return maxf(_drain_from * (1.0 - (_now() - _start) / DRAIN_TIME), 0.0)
		State.OK:
			return 1.0
		State.IDLE:
			return clampf(preview, 0.0, 1.0) if preview >= 0.0 else 0.0
	return 0.0


## How much of the hold TIME went by, 0 to 1 (linear; 1 when done or not holding).
func hold_ratio() -> float:
	if state != State.HOLDING or _done:
		return 1.0 if _done else 0.0
	return clampf((_now() - _start) / maxf(effective_hold_time(), 0.001), 0.0, 1.0)


## The fill for a time ratio: ease-out 1 - (1 - r)^k, k = 1 + ease_out / 50 (theme, 0 to 100:
## 0 = linear, 50 = quadratic, 100 = cubic).
func eased(r: float) -> float:
	var e := look_int(&"ease_out", role_type())
	if e <= 0:
		return r
	return 1.0 - pow(1.0 - r, 1.0 + e / 50.0)


## The shake now (whole px, left / right): from shake_from % of the hold time it grows to
## shake_px (theme; 0 = none, the Save / Accept looks have none). Only while filling.
func shake_offset() -> Vector2:
	var px := look_int(&"shake_px", role_type())
	if px <= 0 or state != State.HOLDING or _done:
		return Vector2.ZERO
	var from := clampf(look_int(&"shake_from", role_type()) / 100.0, 0.0, 0.99)
	var r := hold_ratio()
	if r < from:
		return Vector2.ZERO
	var amp := ceili(px * (r - from) / (1.0 - from))
	var step := int((_now() - _start) * SHAKE_HZ)
	return Vector2(amp if step % 2 == 0 else -amp, 0)


## Moves only the button's DRAWING (its canvas transform), never its place or hit area: the
## pointer can't slip off the button and cancel the hold.
func _apply_shake() -> void:
	if _button == null or not _button.is_inside_tree():
		return
	var xf := _button.get_transform()
	xf.origin += shake_offset()
	RenderingServer.canvas_item_set_transform(_button.get_canvas_item(), xf)


func is_ok() -> bool:
	return state == State.OK or (state == State.IDLE and preview > 1.0)


func _active() -> bool:
	return state != State.IDLE or preview >= 0.0


# --- Hold ---

func _on_down() -> void:
	if effective_hold_time() <= 0.0 or _button.disabled:
		return
	_by_mouse = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_done = false
	_set_state(State.HOLDING)


func _on_up() -> void:
	if state != State.HOLDING:
		return
	if _done:
		_set_state(State.IDLE)
		return
	if _now() - _start < TAP_TIME:
		_set_state(State.HICCUP)
		tapped.emit()
	else:
		_cancel()


func _on_pressed() -> void:
	if effective_hold_time() <= 0.0:
		confirmed.emit()


func _on_mouse_exited() -> void:
	if state == State.HOLDING and _by_mouse and not _done:
		_cancel()


func _on_focus_exited() -> void:
	if state == State.HOLDING and not _by_mouse and not _done:
		_cancel()


func _input(event: InputEvent) -> void:
	if state == State.HOLDING and not _done and event.is_action_pressed(&"ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()


## Stops a hold that is filling (drains; nothing emitted but `canceled`).
func cancel() -> void:
	if state == State.HOLDING and not _done:
		_cancel()


func _cancel() -> void:
	_drain_from = progress()
	_set_state(State.DRAINING)
	canceled.emit()


func _set_state(s: State) -> void:
	state = s
	_start = _now()
	_apply_shake()  # Leaving HOLDING = back in place.
	set_process(s != State.IDLE or _arming)
	set_process_input(s == State.HOLDING)
	_refresh_look()


func _process(_delta: float) -> void:
	_tick()


func _tick() -> void:
	_tick_arm()
	var t := _now() - _start
	match state:
		State.HOLDING:
			if _done:
				pass
			elif _button == null or _button.disabled:
				_cancel()
			elif t >= effective_hold_time():
				_done = true
				_set_state(State.OK)
				confirmed.emit()
				return
			_apply_shake()
		State.DRAINING:
			if t >= DRAIN_TIME:
				_set_state(State.IDLE)
		State.HICCUP:
			if t >= HICCUP_TIME:
				_set_state(State.IDLE)
		State.OK:
			if t >= OK_TIME:
				_set_state(State.HOLDING if _held() else State.IDLE)
				return
	_redraw()


func _held() -> bool:
	return _done and _button != null and _button.is_pressed()


# --- What the button shows while we act (overrides on the button, always put back) ---

## While active, the button's boxes give way to empty ones with the same margins (the text never
## moves) and our layers draw the box behind the text; the "ok" hides the text for the check.
func _refresh_look() -> void:
	if _button == null or not is_inside_tree() or Engine.is_editor_hint():
		_redraw()
		return
	_applying = true
	var ok := is_ok()
	var b := _button as Button
	if _active():
		_take_boxes()
	else:
		_give_boxes()
	if b and ok and not b.text.is_empty() and resolved_shape() != Shape.RING:
		_lock_width(b)
		_set_fonts(Color.TRANSPARENT)
	else:
		_give_fonts()
		_unlock_width()
	_applying = false
	_redraw()


func _restore() -> void:
	_give_boxes()
	_give_fonts()
	_unlock_width()


func _take_boxes() -> void:
	if not _saved_boxes.is_empty():
		if _button.get_theme_stylebox(&"normal") == _our_boxes.get(&"normal"):
			return
		_saved_boxes.clear()  # The button put its own boxes back (a UIVariantButton re-applying): take them again.
	for n in _BOXES:
		var box := _button.get_theme_stylebox(n)
		_saved_boxes[n] = [box, _button.get_theme_stylebox(n) if _button.has_theme_stylebox_override(n) else null]
		var empty := StyleBoxEmpty.new()
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			empty.set_content_margin(side, box.get_content_margin(side) if box else 0.0)
		_our_boxes[n] = empty
		_button.add_theme_stylebox_override(n, empty)


func _give_boxes() -> void:
	if _saved_boxes.is_empty() or _button == null:
		return
	for n: StringName in _saved_boxes:
		var own: Variant = _saved_boxes[n][1]
		if own == null:
			_button.remove_theme_stylebox_override(n)
		else:
			_button.add_theme_stylebox_override(n, own)
	_saved_boxes.clear()
	_our_boxes.clear()


## The button's real box for its draw mode (ours replaced it on the button).
func _real_box() -> StyleBox:
	var n := _MODE_BOX[_button.get_draw_mode()]
	if _saved_boxes.has(n):
		return _saved_boxes[n][0]
	return _button.get_theme_stylebox(n)


func _set_fonts(c: Color) -> void:
	if _saved_fonts.is_empty():
		_check_color = _button.get_theme_color(_MODE_FONT[_button.get_draw_mode()])
		for n in _FONT_COLORS:
			_saved_fonts[n] = _button.get_theme_color(n) if _button.has_theme_color_override(n) else null
	for n in _FONT_COLORS:
		if _button.has_theme_color_override(n) and _button.get_theme_color(n) == c:
			continue  # Unchanged: no theme_changed for nothing.
		_button.add_theme_color_override(n, c)


func _give_fonts() -> void:
	if _saved_fonts.is_empty() or _button == null:
		return
	for n: StringName in _saved_fonts:
		if _saved_fonts[n] == null:
			_button.remove_theme_color_override(n)
		else:
			_button.add_theme_color_override(n, _saved_fonts[n])
	_saved_fonts.clear()


## The check stands in for the text: the width must not shrink.
func _lock_width(b: Button) -> void:
	if _locked_width:
		return
	_locked_width = true
	_min_x_before = b.custom_minimum_size.x
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, b.size.x)


func _unlock_width() -> void:
	if _locked_width and _button:
		_button.custom_minimum_size.x = _min_x_before
	_locked_width = false


# --- Recolor (the skin piece in another color: outline kept, light / lip from the ramp) ---

## The background color a box draws (what `darken` steps down from).
static func box_bg(box: StyleBox) -> Color:
	if box is UISkinStyleBox:
		var sb := box as UISkinStyleBox
		if sb.color.a > 0.0:
			return sb.color
		var roles := UISkin.roles(sb.piece)
		for k: String in roles:
			if roles[k] == "bg":
				return Color(k)
	elif box is UIVariantStyleBox:
		return (box as UIVariantStyleBox).colors()["bg"]
	elif box is StyleBoxFlat:
		return (box as StyleBoxFlat).bg_color
	return UIPalette.SURFACE


## `box` drawn with its background in `c` (snapped to the Paleta Vivi, so the ramp has neighbors).
func tinted(box: StyleBox, c: Color) -> StyleBox:
	if box == null:
		return null
	c = UIPalette.snap(Color(c, 1.0))
	var key := "%d:%s" % [box.get_instance_id(), c.to_html()]
	if _tints.has(key):
		return _tints[key]
	var out: StyleBox = box
	if box is UISkinStyleBox:
		out = box.duplicate()
		(out as UISkinStyleBox).color = c
	elif box is UIVariantStyleBox and (box as UIVariantStyleBox).variant:
		out = box.duplicate()
		var v := (box as UIVariantStyleBox).variant.duplicate() as UIVariant
		v.bg = c
		(out as UIVariantStyleBox).variant = v
	elif box is StyleBoxFlat:
		out = box.duplicate()
		(out as StyleBoxFlat).bg_color = c
	if _tints.size() >= _TINT_CAP:
		_tints.erase(_tints.keys()[0])
	_tints[key] = out
	return out


# --- Drawing (whole pixels) ---

func _redraw() -> void:
	queue_redraw()
	if is_instance_valid(_base):
		_base.queue_redraw()
	if is_instance_valid(_fill):
		_fill.queue_redraw()
	_sync_layers()


## Sizes the cut layers to the fill: the recolored box and the copy of the text.
func _sync_layers() -> void:
	if _button == null or not is_instance_valid(_base) or not is_instance_valid(_fill):
		return
	var full := Vector2(_button.size)
	_base.position = Vector2.ZERO
	_base.size = full
	var w := fill_width() if _active() and resolved_shape() == Shape.FILL else 0
	_fill.position = Vector2.ZERO
	_fill.size = Vector2(w, full.y)
	_fill.visible = w > 0
	_sync_clip(w)


## The body fill's width now (whole px, from the button's left edge).
func fill_width() -> int:
	return HICCUP_PX if state == State.HICCUP else floori(int(size.x) * progress())


## Behind the text: the real box, `darken` ramp steps down while held.
func _draw_base() -> void:
	if _saved_boxes.is_empty() or _button == null:
		return
	var box := _real_box()
	var dark := look_int(&"darken")
	if dark > 0 and _active() and not is_ok():
		box = tinted(box, UIPalette.ramp_step(UIPalette.snap(box_bg(box)), -dark))
	if box:
		_base.draw_style_box(box, Rect2(Vector2.ZERO, _button.size))


## Behind the text, cut at the fill: the same box recolored in the fill (or ok) color.
func _draw_fill() -> void:
	if _saved_boxes.is_empty() or _button == null:
		return
	var c := look_color(&"ok_color") if is_ok() else look_color(&"fill_color")
	var box := tinted(_real_box(), c)
	if box:
		_fill.draw_style_box(box, Rect2(Vector2.ZERO, _button.size))


## The text over the fill: a copy of the button (same class, theme, size, text: the text lands on
## the very same pixels) with empty boxes and the fill_text_color, cut where the fill ends.
func _sync_clip(w: int) -> void:
	var b := _button as Button
	var on := w > 0 and b != null and not b.text.is_empty() and not is_ok()
	_clip.visible = on
	if not on:
		return
	if _clone == null or not is_instance_valid(_clone):
		_clone = b.duplicate(Node.DUPLICATE_SCRIPTS) as Button
		for c in _clone.get_children():
			_clone.remove_child(c)
			c.free()
		if &"arm_time" in _clone:
			_clone.set(&"arm_time", 0.0)  # A destructive copy must not lock (nor draw its countdown).
		if &"hold_to_confirm" in _clone:
			_clone.set(&"hold_to_confirm", false)  # Nor get a hold of its own.
		_clone.focus_mode = Control.FOCUS_NONE
		_clone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clone.tooltip_text = ""
		_clip.add_child(_clone)
	_clone.text = b.text
	_clone.custom_minimum_size = b.custom_minimum_size
	_clone.position = Vector2.ZERO
	_clone.size = b.size
	# Every state of the copy = the button's box margins NOW (pressed = text 1 px down).
	var real := _real_box()
	var empty := StyleBoxEmpty.new()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		empty.set_content_margin(side, real.get_content_margin(side) if real else 0.0)
	var text_c := look_color(&"fill_text_color")
	for n in _BOXES:
		_clone.add_theme_stylebox_override(n, empty)
	for n in _FONT_COLORS:
		_clone.add_theme_color_override(n, text_c)
	_clip.position = Vector2.ZERO
	_clip.size = Vector2(w, size.y)


## Front layer (over the text): the bar, the ring and the check.
func _draw() -> void:
	var p := progress()
	var hiccup := state == State.HICCUP
	var ok := is_ok()
	var color := look_color(&"ok_color") if ok else look_color(&"fill_color")
	match resolved_shape():
		Shape.RING:
			if p > 0.0 or hiccup:
				_draw_ring(p, color, hiccup)
		Shape.BAR:
			if p > 0.0 or hiccup:
				_draw_bar(p, color, hiccup)
	if ok and not _saved_fonts.is_empty():
		_draw_check()
	if _arming:
		_draw_arm_bar()


## The arm lock's countdown: the UIDestructiveButton's bar (track INK 50%, yellow emptying right
## to left), in the BAR slot.
func _draw_arm_bar() -> void:
	var full := int(size.x) - 2 * BAR_INSET
	var y := int(size.y) - BAR_FROM_BOTTOM
	var w := floori(full * arm_left() / maxf(arm_time, 0.001))
	draw_rect(Rect2(BAR_INSET, y, full, 1), Color(UIPalette.TEXT_ON_LIGHT, 0.5))
	if w > 0:
		draw_rect(Rect2(BAR_INSET, y, w, 1), UIPalette.ACCENT)


func _draw_bar(p: float, color: Color, hiccup: bool) -> void:
	var full := int(size.x) - 2 * BAR_INSET
	var y := int(size.y) - BAR_FROM_BOTTOM
	var w := HICCUP_PX if hiccup else floori(full * p)
	draw_rect(Rect2(BAR_INSET, y, full, 1), Color(UIPalette.TEXT_ON_LIGHT, 0.5))
	if w > 0:
		draw_rect(Rect2(BAR_INSET, y, w, 1), color)


## The ring = the outline rule of fx_outline.gdshader (8 neighbours, so the corners join), worked
## out ONCE from the button's real art in its current state (pressed = the art 1 px down, the ring
## follows it): OUT = transparent pixels up to `stroke` px from the art, IN = the art's own edge
## band `stroke` px deep, CENTER = half each (2 px = 1 out + 1 in; 1 px = out, like the shader).
## Then it fills by ANGLE around the button's center, clockwise from 12 o'clock (radial).
## Returns the stroke's pixels in fill order, in the button's pixels.
func ring_pixels() -> Array[Vector2i]:
	var box := _real_box() if _button else null
	var s := maxi(look_int(&"stroke"), 1)
	var side := look_int(&"stroke_side")
	var t_out := s if side == Side.OUT else (0 if side == Side.IN else (s + 1) / 2)
	var t_in := s - t_out
	var art := art_mask(box)
	var key := "%s:%d:%d" % [art[&"key"], t_out, t_in]
	if _ring_cache.get(&"key", "") == key:
		return _ring_cache[&"pixels"]
	var origin: Vector2i = art[&"origin"]
	var w: int = art[&"size"].x
	var h: int = art[&"size"].y
	var bits: PackedByteArray = art[&"bits"]
	var opaque := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h and bits[y * w + x] == 1
	var pts: Array[Vector2i] = []
	for y in range(-t_out, h + t_out):
		for x in range(-t_out, w + t_out):
			var on: bool = opaque.call(x, y)
			var r := t_in if on else t_out
			if r <= 0:
				continue
			var hit := false
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if opaque.call(x + dx, y + dy) != on:
						hit = true
						break
				if hit:
					break
			if hit:
				pts.append(origin + Vector2i(x, y))
	var center := Vector2(size) / 2.0
	var angle := func(p: Vector2i) -> float:
		var d := Vector2(p) + Vector2(0.5, 0.5) - center
		return fposmod(atan2(d.x, -d.y), TAU)  # 0 = up, growing clockwise.
	pts.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return angle.call(a) < angle.call(b))
	_ring_cache = {&"key": key, &"pixels": pts}
	return pts


## The button's art as drawn by its box right now, as a mask: {origin (button px, may be
## negative: the piece's transparent padding), size, bits (1 = drawn), key}. Rebuilds the skin's
## nine-slice on the CPU (same math as UISkin.nine_patch). A box that is not a skin piece = its rect.
func art_mask(box: StyleBox) -> Dictionary:
	var piece := ""
	var scale := 1
	if box is UISkinStyleBox:
		piece = (box as UISkinStyleBox).piece
		scale = (box as UISkinStyleBox).pixel_scale
	elif box is UIVariantStyleBox and (box as UIVariantStyleBox).variant:
		var vb := box as UIVariantStyleBox
		piece = UIVariantStyleBox.piece_for(vb.variant.kind, vb.state)
		scale = UISkin.SCALE
	var bs := Vector2i(size)
	var key := "%s:%d:%dx%d" % [piece, scale, bs.x, bs.y]
	if _mask_cache.get(&"key", "") == key:
		return _mask_cache
	var out := {&"key": key, &"origin": Vector2i.ZERO, &"size": bs, &"bits": PackedByteArray()}
	var img := UISkin._sheet_image() if piece != "" and UISkin.PIECES.has(piece) else null
	if img == null:
		var full := PackedByteArray()
		full.resize(bs.x * bs.y)
		full.fill(1)
		out[&"bits"] = full
		_mask_cache = out
		return out
	var src := UISkin.cell(piece)
	var p := UISkin.padding(piece)
	var am := UISkin.margins(piece)
	var m := Vector4i(p.x + am.x, p.y + am.y, p.z + am.z, p.w + am.w)
	var dw := bs.x + (p.x + p.z) * scale
	var dh := bs.y + (p.y + p.w) * scale
	var xs := _slice_map(dw, src.position.x, src.size.x, m.x, m.z, scale)
	var ys := _slice_map(dh, src.position.y, src.size.y, m.y, m.w, scale)
	var bits := PackedByteArray()
	bits.resize(dw * dh)
	for y in dh:
		for x in dw:
			bits[y * dw + x] = 1 if img.get_pixel(xs[x], ys[y]).a > 0.0 else 0
	out[&"origin"] = Vector2i(-p.x * scale, -p.y * scale)
	out[&"size"] = Vector2i(dw, dh)
	out[&"bits"] = bits
	_mask_cache = out
	return out


## Source column (or row) of every destination one in a nine-slice: the two ends keep their size,
## the middle stretches (nearest).
static func _slice_map(dest: int, src_at: int, src_len: int, lo: int, hi: int, scale: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(dest)
	var mid_src := maxi(src_len - lo - hi, 1)
	var mid_dest := maxi(dest - (lo + hi) * scale, 1)
	for d in dest:
		if d < lo * scale:
			out[d] = src_at + d / scale
		elif d >= dest - hi * scale:
			out[d] = src_at + src_len - hi + (d - (dest - hi * scale)) / scale
		else:
			out[d] = src_at + lo + mini((d - lo * scale) * mid_src / mid_dest, mid_src - 1)
	return out


func _draw_ring(p: float, color: Color, hiccup: bool) -> void:
	var pts := ring_pixels()
	var n := HICCUP_PX if hiccup else floori(pts.size() * p)
	for i in mini(n, pts.size()):
		draw_rect(Rect2(pts[i], Vector2.ONE), color)


## The check where the text was (text buttons; icon buttons keep their icon), in the color the
## text has on the ok fill (FILL) or the button's own (BAR).
func _draw_check() -> void:
	var b := _button as Button
	if b == null:
		return
	var small := UIIcon.has_small()
	var side := UIIcon.side(small)
	var box := _real_box()
	var band := size.y - box.content_margin_top - box.content_margin_bottom
	var pos := Vector2(floorf((size.x - side) / 2.0), box.content_margin_top + floorf((band - side) / 2.0))
	var c: Color = look_color(&"fill_text_color", role_type()) if resolved_shape() == Shape.FILL else _check_color
	draw_texture_rect_region(load(UIIcon.SHEET), Rect2(pos, Vector2(side, side)),
			UIIcon.region(UIIcon.Icon.CHECK, small), c)
