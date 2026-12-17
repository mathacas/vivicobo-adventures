@tool
class_name UISnackbar
extends Control
## Short feedback toast for the PLAYER ("Salvo!", "Mochila cheia"): slides in, waits, slides out.
## Messages posted while one is showing wait in a queue (FIFO), one at a time.
## Put ONE per screen, on a CanvasLayer above the game; post with `post(text, kind)`.
## Look: the theme's UISnackbarInfo / Ok / Error (skin pieces snackbar_*). Moves in whole base
## pixels (pixel perfect). Ignores the mouse: it never blocks a click.
## Place (rule 67, the fields a LayoutTunable finds by name): the toast's `anchor_point` (0 top-left ...
## 8 bottom-right) on its anchor rect's same point + `anchor_offset`. The anchor rect = its layout
## tunable's anchor_rect() (when it has one), else the parent's rect. `corner` is a shortcut that sets
## both (EDGE px in from that corner). The node's own rect IS the toast's resting rect (the layout
## guides see it); the animation only moves the drawing inside it.
## Entrance by the anchor (DS "Movimento"): right column comes in from the right, left column from the
## left, top-middle from the top, bottom-middle from the bottom; from just PAST the screen edge (never
## the safe box's) to its place. The center only fades.
## Tools and the debug menu have their OWN one: `for_tools` on, bottom right, on the debug kit's layer
## (a HUD Layout piece, "Tool snackbar") and one per tool scene (design_system, test_fx,
## test_time_weather). Tool code posts with the static `UISnackbar.post_tool(self, text, kind)` (finds
## the one in the same viewport; none = nothing happens), next to the "ok" on the button
## (UIHoldConfirm). Game code never uses post_tool.

enum Kind { INFO, OK, ERROR }
enum Corner { BOTTOM_LEFT, BOTTOM_CENTER, BOTTOM_RIGHT, TOP_LEFT, TOP_CENTER, TOP_RIGHT }

const STYLES := [&"UISnackbarInfo", &"UISnackbarOk", &"UISnackbarError"]
## Distance from the screen edge `corner` uses (base px).
const EDGE := UIPalette.PAD_XXL
## Group of the tool snackbars (post_tool looks here).
const TOOL_GROUP := &"tool_snackbar"
## Corner -> anchor point.
const CORNER_POINTS: Array[int] = [6, 7, 8, 0, 1, 2]
## The HUD Layout preview's message (tool text).
const PREVIEW_MESSAGE := "Saved (example)"

## Shortcut: anchor_point on that corner and anchor_offset EDGE px in from it.
@export var corner := Corner.BOTTOM_CENTER:
	set(value):
		corner = value
		anchor_point = CORNER_POINTS[clampi(value, 0, CORNER_POINTS.size() - 1)]
		var h := anchor_point % 3
		var v := anchor_point / 3
		anchor_offset = Vector2i(EDGE * (1 - h), EDGE * (1 - v))
## Tool snackbar (debug menu, tool scenes): joins TOOL_GROUP so post_tool finds it.
## Turn it on with corner BOTTOM_RIGHT.
@export var for_tools := false:
	set(value):
		for_tools = value
		if value:
			add_to_group(TOOL_GROUP)
		elif is_in_group(TOOL_GROUP):
			remove_from_group(TOOL_GROUP)
## The toast's point (0 top-left ... 8 bottom-right) that sits on the anchor rect's same point.
@export_range(0, 8, 1) var anchor_point := 7:
	set(value):
		anchor_point = clampi(value, 0, 8)
		_place(_t)
## Whole px from that point.
@export var anchor_offset := Vector2i(0, -EDGE):
	set(value):
		anchor_offset = value
		_place(_t)
## Seconds fully shown.
@export_range(0.5, 10.0, 0.1) var duration := 2.0
## Seconds of the slide in (and out).
@export_range(0.05, 1.0, 0.01) var slide_time := 0.15
## Max messages waiting (the oldest waiting one is dropped when full). 0 = no limit.
@export_range(0, 20) var max_queue := 4
## Editor preview text (empty = hidden in the editor).
@export var preview_text := "":
	set(value):
		preview_text = value
		if Engine.is_editor_hint() and is_node_ready():
			_show_now(value, preview_kind)
@export var preview_kind := Kind.OK:
	set(value):
		preview_kind = value
		if Engine.is_editor_hint() and is_node_ready():
			_show_now(preview_text, value)

## A message started showing.
signal shown(text: String, kind: Kind)
## The last message left (queue empty).
signal emptied

var _panel: PanelContainer
var _label: Label
var _queue: Array = []
var _tween: Tween
## 0 = out (past the screen edge, or faded), 1 = in place.
var _t := 0.0
var _layout_preview := false  # The HUD Layout preview holds the example up (rule 67).


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel, false, Node.INTERNAL_MODE_FRONT)
	_label = Label.new()
	_panel.add_child(_label)
	_panel.resized.connect(func() -> void: _place(_t))


func _enter_tree() -> void:
	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_replace):
		vp.size_changed.connect(_replace)
	var p := get_parent() as Control
	if p and not p.resized.is_connected(_replace):
		p.resized.connect(_replace)


func _exit_tree() -> void:
	var vp := get_viewport()
	if vp and vp.size_changed.is_connected(_replace):
		vp.size_changed.disconnect(_replace)
	var p := get_parent() as Control
	if p and p.resized.is_connected(_replace):
		p.resized.disconnect(_replace)


func _ready() -> void:
	var t: Variant = _tunable()
	if t and t.has_signal(&"placement_changed"):
		t.placement_changed.connect(_replace)  # The safe zone changed, or respect_safe.
	if Engine.is_editor_hint():
		_show_now(preview_text, preview_kind)
	_replace.call_deferred()  # The tunable registered (and maybe applied the file) by then.


## Posts on the tool snackbar of `from`'s viewport (the debug layer or the tool scene). No tool
## snackbar there = nothing happens. Tools only: game screens have their own snackbar.
static func post_tool(from: Node, text: String, kind := Kind.INFO) -> void:
	if from == null or not from.is_inside_tree():
		return
	var vp := from.get_viewport()
	for n: Node in from.get_tree().get_nodes_in_group(TOOL_GROUP):
		if n is UISnackbar and n.get_viewport() == vp and n.is_visible_in_tree():
			(n as UISnackbar).post(text, kind)
			return


## Queue a message. Shows at once when nothing is showing.
func post(text: String, kind := Kind.INFO) -> void:
	if max_queue > 0 and _queue.size() >= max_queue:
		_queue.pop_front()
	_queue.append([text, kind])
	if not is_busy():
		_next()


## A message is on screen (or sliding).
func is_busy() -> bool:
	return _panel.visible


## Messages still waiting (not counting the one on screen).
func pending() -> int:
	return _queue.size()


## Drops the queue and hides the current one at once.
func clear() -> void:
	_queue.clear()
	if _tween:
		_tween.kill()
	_panel.visible = false
	_place(0.0)


## The text on screen ("" = none).
func current_text() -> String:
	return _label.text if _panel.visible else ""


## Where it comes from: (1, 0) = from the right, (-1, 0) from the left, (0, -1) from the top,
## (0, 1) from the bottom, (0, 0) = the center (fades).
func slide_dir() -> Vector2i:
	var h := anchor_point % 3
	var v := anchor_point / 3
	if h == 0:
		return Vector2i(-1, 0)
	if h == 2:
		return Vector2i(1, 0)
	if v == 0:
		return Vector2i(0, -1)
	if v == 2:
		return Vector2i(0, 1)
	return Vector2i.ZERO


## The drawing's offset from its place now (whole px; zero when settled).
func slide_offset() -> Vector2i:
	return Vector2i(_panel.position)


## The kit's HUD Layout preview (rule 67, found by name): on = the example message comes in and
## stays; off = it leaves as usual and the queue goes on. Only visual.
func layout_preview(on: bool) -> void:
	if on == _layout_preview:
		return
	_layout_preview = on
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if on:
		_set_look(PREVIEW_MESSAGE, Kind.OK)
		_panel.visible = true
		_tween.tween_method(_place, _t, 1.0, slide_time)
	else:
		_tween.tween_method(_place, _t, 0.0, slide_time)
		_tween.tween_callback(_next)


func _next() -> void:
	if _layout_preview:
		return  # The preview holds the place; the queue waits for it.
	if _queue.is_empty():
		_panel.visible = false
		emptied.emit()
		return
	var m: Array = _queue.pop_front()
	_set_look(m[0], m[1])
	_panel.visible = true
	_place(0.0)
	shown.emit(m[0], m[1])
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_place, 0.0, 1.0, slide_time)
	_tween.tween_interval(duration)
	_tween.tween_method(_place, 1.0, 0.0, slide_time)
	_tween.tween_callback(_next)


func _show_now(text: String, kind: int) -> void:
	if text.is_empty():
		_panel.visible = false
		return
	_set_look(text, kind)
	_panel.visible = true
	_place(1.0)


func _set_look(text: String, kind: int) -> void:
	_panel.theme_type_variation = STYLES[clampi(kind, 0, STYLES.size() - 1)]
	_label.text = UISettings.cased(text)
	_panel.reset_size()


func _replace() -> void:
	_place(_t)


## Places the node on its resting rect and the toast at `t` (0 = just past the screen edge or
## faded, 1 = in place), in WHOLE base pixels.
func _place(t: float) -> void:
	_t = t
	if _panel == null or not is_inside_tree():
		return
	var s := _panel.get_combined_minimum_size()
	_panel.size = s
	var r := _anchor_rect()
	var f := Vector2((anchor_point % 3) * 0.5, (anchor_point / 3) * 0.5)
	var rest := (Vector2(r.position) + Vector2(r.size) * f - s * f).floor() + Vector2(anchor_offset)
	var parent_at := (get_parent() as Control).global_position if get_parent() is Control else Vector2.ZERO
	var at := rest - parent_at
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = at.x
	offset_top = at.y
	offset_right = at.x + s.x
	offset_bottom = at.y + s.y
	var d := slide_dir()
	var out := _out_distance(Rect2(rest, s), d)
	_panel.position = Vector2(d * roundi((1.0 - t) * out))
	_panel.modulate.a = clampf(t, 0.0, 1.0) if d == Vector2i.ZERO else 1.0


## Px from the resting rect `rest` to fully past the screen edge in direction `d`.
func _out_distance(rest: Rect2, d: Vector2i) -> int:
	var b := _screen_rect()
	var dist := 0.0
	if d.x > 0:
		dist = b.end.x - rest.position.x
	elif d.x < 0:
		dist = rest.end.x - b.position.x
	elif d.y > 0:
		dist = b.end.y - rest.position.y
	elif d.y < 0:
		dist = rest.end.y - b.position.y
	return maxi(ceili(dist), 0)


## The rect it anchors in: its layout tunable's anchor_rect() (inside the safe zone when the piece
## respects it), else the parent's rect. Found by method: a DS component does not know the debug kit.
func _anchor_rect() -> Rect2i:
	var t := _tunable()
	if t and not Engine.is_editor_hint():
		return t.call(&"anchor_rect")
	return Rect2i(_screen_rect())


## The edge it slides past: the visible screen (with a tunable), else the parent's rect.
func _screen_rect() -> Rect2:
	if _tunable() and not Engine.is_editor_hint():
		return get_viewport().get_visible_rect()
	var p := get_parent() as Control
	if p:
		return Rect2(p.global_position.round(), p.size.round())
	return get_viewport().get_visible_rect() if is_inside_tree() else Rect2(0, 0, 640, 360)


func _tunable() -> Node:
	for c in get_children():
		if c.has_method(&"anchor_rect"):
			return c
	return null
