class_name ScanCard
extends Control
## Scanner speech bubble: dirt name and how to clean it, one row per item (icon + name). A missing
## item is its icon as a silhouette in the text colour and "???". Card and tail are one squircle shape. The
## node's origin is the tail tip, just above the dirt blob (result.point and radius projected every
## frame), so it pops from there.
## present(result): {"title": String, "point": Vector3, "radius": float (m),
##                   "needs": [{"id": StringName, "name": String, "owned": bool}]}

const WIDTH := 330.0
const SECONDS := 4.0
const PAD := Vector2(26, 20)
const PAD_TOP := 12.0             ## the title font adds its own air above the capitals
const JOIN_ROUND := 14.0
const TEXT_WIDTH := WIDTH - PAD.x * 2.0
const ICON := 48.0
const ICON_PATH := "res://assets/ui/icons/%s.svg"
const TAIL := 48.0                ## from the tail tip to the bubble
const GAP := 12.0                 ## from the tail tip to the dirt blob
const TIP_RETRACT := 9.6          ## how far the rounded tip stays behind its outline point
const DEFAULT_RADIUS := 0.25      ## blob radius (m) when the result has none
const SILHOUETTE := preload("res://scripts/ui/hud/silhouette.gdshader")
const MARGIN := 24.0              ## to the screen edges
const BOTTOM_MARGIN := 96.0       ## keeps off the controls hint
const FLOAT_PX := 4.0

## Tail corners where it meets the card: rounded fillet or straight join.
@export var tail_join_rounded := true

var _shape := HudStyle.paper(26)
var _panel: PanelContainer
var _title: Label
var _caption: Label
var _needs: BoxContainer
var _tween: Tween
var _point = null  ## Vector3, or null (no point: the bubble sits at the screen centre)
var _radius := DEFAULT_RADIUS
var _active := false
var _time := 0.0
var _below := false  ## bubble under the dirt (no room above)


func _init() -> void:
	name = "ScanCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = 100  # After the camera moved this frame.
	visible = false

	# The panel only lays out the content; _draw paints card + tail as one shape.
	var padding := StyleBoxEmpty.new()
	padding.content_margin_left = PAD.x
	padding.content_margin_right = PAD.x
	padding.content_margin_top = PAD_TOP
	padding.content_margin_bottom = PAD.y + 2.0
	_panel = HudStyle.panel(padding)
	_panel.custom_minimum_size.x = WIDTH
	add_child(_panel)
	var col := HudStyle.stack(true, 2)
	_panel.add_child(col)
	_title = _wrapped(HudStyle.title("", 32, HudStyle.PURPLE_DEEP), TEXT_WIDTH)
	col.add_child(_title)
	_caption = HudStyle.body("Como limpar", 16, HudStyle.INK_SOFT, 600)
	col.add_child(_caption)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	col.add_child(gap)
	_needs = HudStyle.stack(true, 8)
	col.add_child(_needs)


func present(result: Dictionary) -> void:
	_title.text = str(result.get("title", ""))
	for c in _needs.get_children():
		_needs.remove_child(c)
		c.queue_free()
	var needs: Array = result.get("needs", [])
	_caption.visible = not needs.is_empty()
	if needs.is_empty():
		_needs.add_child(_wrapped(HudStyle.body("Nada a limpar aqui ✨", 21, HudStyle.INK, 600), TEXT_WIDTH))
	for n: Dictionary in needs:
		_needs.add_child(_item_row(n))
	if str(result.get("scrub", "")) != "":
		_needs.add_child(_scrub_row(str(result.scrub), StringName(str(result.get("scrub_item", "")))))  # needs a SQUARE action (rug: Esfregar, wax: Polir)
	_point = result.get("point")
	_radius = float(result.get("radius", DEFAULT_RADIUS))
	_active = true
	_time = 0.0
	_panel.reset_size()
	_panel.reset_size.call_deferred()  # Again once the containers have sorted the new rows.
	_follow()
	_pop()


func dismiss() -> void:
	if not _active:
		return
	_restart()
	_shrink_out()


func _process(delta: float) -> void:
	if not _active:
		return
	_time += delta
	_follow()


## Keep the whole bubble above the dirt blob on screen (below it, tail up, if there is no room),
## inside the screen. The origin is the tail's visible tip, GAP px off the blob's edge.
func _follow() -> void:
	if not is_inside_tree():
		return
	var screen := get_viewport().get_visible_rect().size
	var x := screen.x * 0.5
	var top := screen.y * 0.5
	var bottom := top
	var camera := get_viewport().get_camera_3d()
	if _point != null and camera:
		if camera.is_position_behind(_point):
			visible = false
			return
		var center := camera.unproject_position(_point)
		x = center.x
		top = center.y
		bottom = center.y
		for i in 12:  # Screen extent of the blob's circle on the floor.
			var p: Vector3 = _point + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0) * _radius
			if camera.is_position_behind(p):
				continue
			var y := camera.unproject_position(p).y
			top = minf(top, y)
			bottom = maxf(bottom, y)
	visible = true
	var s := _panel.size
	var room_above := top - GAP - TAIL - MARGIN
	var room_below := screen.y - BOTTOM_MARGIN - bottom - GAP - TAIL
	_below = room_above < s.y and room_below > room_above
	var tip := Vector2(x, bottom + GAP if _below else top - GAP)
	position = tip
	var at := Vector2(tip.x - s.x * 0.5, tip.y + TAIL if _below else tip.y - TAIL - s.y)
	at.x = clampf(at.x, MARGIN, maxf(screen.x - MARGIN - s.x, MARGIN))
	at.y = clampf(at.y, MARGIN, maxf(screen.y - BOTTOM_MARGIN - s.y, MARGIN))
	_panel.position = at - tip + Vector2(0.0, sin(_time * 2.6) * FLOAT_PX)
	queue_redraw()


## Card with its tail: one shape, one shadow.
func _draw() -> void:
	var rect := Rect2(_panel.position, _panel.size)
	# The outline's tail point goes past the origin: rounding the tip pulls it back.
	var point := Vector2(0.0, -TIP_RETRACT if _below else TIP_RETRACT)
	# No tail when the clamped bubble already covers the tip.
	var clear := rect.position.y > point.y if _below else rect.end.y < point.y
	_shape.join_round = JOIN_ROUND if tail_join_rounded else 0.0
	_shape.paint(get_canvas_item(), rect, point if clear else null)


## "Poim": from nothing, overshoot, settle.
func _pop() -> void:
	_restart()
	modulate.a = 0.0
	scale = Vector2(0.05, 0.05)
	_tween.tween_property(self, ^"scale", Vector2.ONE * 1.12, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, ^"modulate:a", 1.0, 0.08)
	_tween.tween_property(self, ^"scale", Vector2.ONE * 0.96, 0.10).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_SINE)
	_tween.tween_interval(SECONDS)
	_shrink_out()


func _shrink_out() -> void:
	_tween.tween_property(self, ^"scale", Vector2.ONE * 0.4, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, ^"modulate:a", 0.0, 0.25)
	_tween.tween_callback(func() -> void:
		_active = false
		visible = false)


func _restart() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


func _item_row(need: Dictionary) -> Control:
	var owned: bool = need.get("owned", false)
	var row := HudStyle.stack(false, 14)
	var icon := TextureRect.new()
	var path := ICON_PATH % need.get("id", "")
	if ResourceLoader.exists(path):
		icon.texture = load(path)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.custom_minimum_size = Vector2(ICON, ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not owned:
		var ink := ShaderMaterial.new()  # Silhouette: something still to unlock.
		ink.shader = SILHOUETTE
		ink.set_shader_parameter(&"tint", HudStyle.INK)
		icon.material = ink
	row.add_child(icon)
	var text: String = str(need.get("name", "")) if owned else "???"
	var label := _wrapped(HudStyle.body(text, 23, HudStyle.INK, 600), TEXT_WIDTH - ICON - 14.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	return row


## A wrapped label needs a minimum width, or its height is measured as if it were 0 px wide.
func _wrapped(l: Label, width: float) -> Label:
	l.custom_minimum_size.x = width
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## The SQUARE prompt + the action it needs (each tool has its own second action; human).
func _scrub_row(action: String, item: StringName = &"") -> Control:
	var row := HudStyle.stack(false, 14)
	var icon := TextureRect.new()
	var pad := not Input.get_connected_joypads().is_empty()
	var path := ICON_PATH % item
	if item != &"" and ResourceLoader.exists(path):  # the product's icon + a small SQUARE badge (soap = circle, scrub = square)
		icon.texture = load(path)
		icon.modulate = HudStyle.INK
		var badge := Control.new()
		badge.set_anchors_preset(Control.PRESET_FULL_RECT)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.draw.connect(func() -> void:
			var s := badge.size
			var r := Rect2(s.x - 17.0, s.y - 17.0, 15.0, 15.0)
			badge.draw_rect(r.grow(3.0), Color.WHITE)
			badge.draw_rect(r, HudStyle.PURPLE_DEEP))
		icon.add_child(badge)
	else:
		icon.texture = load("res://assets/ui/prompts/%s.svg" % ("playstation_button_square" if pad else "keyboard_x"))
		icon.modulate = HudStyle.INK  # white prompt art, inked to read on the white card
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.custom_minimum_size = Vector2(ICON, ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := _wrapped(HudStyle.body(action, 23, HudStyle.INK, 600), TEXT_WIDTH - ICON - 14.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	return row
