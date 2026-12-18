class_name RobotSpeech
extends Control
## The robot talks in short machine messages: a wonky radio-style speech bubble with a zig-zag
## lightning tail that points at the robot's speaker (until the Blender model has a `Speaker`
## node: top-front of the shell), pixel-font text typed out like a terminal.
##   RobotSpeech.say("Tanque vazio!")      from anywhere (static; ignored when no HUD exists)
## Messages queue (two at most); the same text within 1.5 s is ignored. `spoke` is the hook for a
## blip sound. It also watches the robot (read-only, like RobotAudio): an item turning on,
## the mop pressed on an empty tank, the robot bumping a rug without the suspension.

signal spoke(text: String)

var _font: FontVariation  # the HUD body font (Rubik), bold
const TEXT_COLOR := HudStyle.INK  # dark text on the white bubble
const FILL_TOP := Color("#ffffff")
const FILL_BOTTOM := Color("#eeeaf8")
const FONT_SIZE := 26
const PAD := Vector2(24, 12)
const MAX_TEXT_W := 520.0
const TAIL_LEN := 64.0
const TAIL_HALF := 16.0
const TILT := -0.035           ## the bubble is a little crooked on purpose
const HOLD_BASE := 1.2         ## s: time to read = base + per character (the noises count), clamped
const HOLD_PER_CHAR := 0.06
const HOLD_MIN := 2.5
const HOLD_MAX := 6.0
const URGENT := ["Tanque vazio!"]  ## these cut in front of whatever is showing
const DEDUPE := 1.5
const MARGIN := 24.0
const FOLLOW := 12.0           ## 1/s: how fast the bubble catches up with the projected robot (exponential, no jitter)
const ITEM_TEXT := {&"suspensao": "Pulo instalado!"}
const NOISE_PRE := ["Bzz!", "Bip!", "Pip pip!", "Blip!", "Bip-bop!", "Bzz bzz!"]
const NOISE_POST := ["Pip!", "Bop!", "Blip!", "Pip pip!", "Bzz!", "Bip!"]
const NOISE_COLOR := "#7a55ee"  # HudStyle.PURPLE

static var _instance: RobotSpeech

var robot: Robot

var _body: Control
var _label: RichTextLabel
var _shape := HudStyle.Squircle.new()
var _tween: Tween
var _queue: Array[String] = []
var _showing := false
var _last_text := ""
var _current := ""
var _last_time := -10.0
var _time := 0.0
var _tip_local := Vector2.ZERO  # tail tip inside the body
var _anchor := Vector2.ZERO   # smoothed screen anchor (the robot's body centre)
var _snap := true
var _items_seen := {}
var _empty_pressed := false


## Say something (queued; ignored if the same text was just said).
static func say(text: String) -> void:
	if _instance != null and is_instance_valid(_instance):
		_instance._say(text)


func _init() -> void:
	name = "RobotSpeech"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = 100  # After the camera moved.
	visible = false
	_shape.top = FILL_TOP
	_shape.bottom = FILL_BOTTOM
	_shape.radius = 16
	_shape.shadow = Color(HudStyle.NIGHT, 0.3)
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.draw.connect(_paint)
	add_child(_body)
	_font = FontVariation.new()
	_font.base_font = HudStyle.BODY_FONT
	_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.scroll_active = false
	_label.fit_content = true
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.add_theme_font_override(&"normal_font", _font)
	_label.add_theme_font_size_override(&"normal_font_size", FONT_SIZE)
	_label.add_theme_color_override(&"default_color", TEXT_COLOR)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_label)


func _ready() -> void:
	_instance = self
	if robot != null:
		_items_seen = robot.items.duplicate()


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _physics_process(_delta: float) -> void:
	if robot == null:
		return
	# an upgrade turned on
	for k: StringName in robot.items:
		if robot.items[k] and not _items_seen.get(k, false):
			_say(ITEM_TEXT.get(k, "%s instalado!" % _item_name(k)))
	_items_seen = robot.items.duplicate()
	# the mop pressed on an empty tank
	var empty := InputMap.has_action(GameInput.MOP) and Input.is_action_pressed(GameInput.MOP) \
			and not robot.wheel_open and DirtKinds.has_tank(robot.product) and robot.water <= 0.0
	if empty and not _empty_pressed:
		_say("Tanque vazio!")
	_empty_pressed = empty
	# a rug edge in the way, no suspension yet
	if not robot.items.get(&"suspensao", false):
		for i in robot.get_slide_collision_count():
			var other := robot.get_slide_collision(i).get_collider() as CollisionObject3D
			if other != null and other.get_collision_layer_value(Rug.LAYER):
				_say("Sem módulo de pulo!")


func _process(delta: float) -> void:
	_time += delta
	if not visible:
		return
	_place(delta)


func _item_name(id: StringName) -> String:
	if DirtKinds.PRODUCTS.has(id):
		return DirtKinds.PRODUCTS[id][0]
	return DirtKinds.ITEMS.get(id, str(id).capitalize())


func _say(text: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if text == _last_text and now - _last_time < DEDUPE:
		return
	_last_text = text
	_last_time = now
	if _showing and text == _current:
		return
	if _showing and URGENT.has(text):
		_queue.clear()
		_show(text)
		return
	if _showing:
		if _queue.size() < 2 and not _queue.has(text):
			_queue.append(text)
		return
	_show(text)


func _show(text: String) -> void:
	_showing = true
	_current = text
	# little robot noises around the message (accent colour), a different pair each time
	var pre: String = NOISE_PRE[randi() % NOISE_PRE.size()]
	var post: String = NOISE_POST[randi() % NOISE_POST.size()]
	var plain := "%s %s %s" % [pre, text, post]
	_label.text = "[color=%s]%s[/color] %s [color=%s]%s[/color]" % [NOISE_COLOR, pre, text, NOISE_COLOR, post]
	_label.visible_ratio = 0.0
	var w := ceilf(_font.get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) + 4.0
	_label.custom_minimum_size = Vector2(w, 0.0)
	_label.size = Vector2(w, 0.0)
	_label.reset_size()
	_body.size = _label.size + PAD * 2.0
	_label.position = PAD
	_body.pivot_offset = _tip_for(_body.size)
	_snap = true
	visible = true
	_place(0.0)
	spoke.emit(text)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	# anticipation (a small squash toward the speaker), pop with overshoot, settle
	scale = Vector2.ONE * 0.3
	modulate.a = 0.0
	_tween.tween_property(self, ^"modulate:a", 1.0, 0.05)
	_tween.tween_property(self, ^"scale", Vector2.ONE * 0.12, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", Vector2.ONE * 1.18, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", Vector2.ONE * 0.93, 0.09).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_label, ^"visible_ratio", 1.0, 0.03 * (text.length() + 12) + 0.05).set_delay(0.22)
	_tween.tween_interval(clampf(HOLD_BASE + HOLD_PER_CHAR * plain.length(), HOLD_MIN, HOLD_MAX))
	_tween.tween_callback(_leave)


func _leave() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"scale", Vector2.ONE * 0.45, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, ^"modulate:a", 0.0, 0.22)
	_tween.tween_callback(_done)


func _done() -> void:
	_current = ""
	_showing = false
	visible = false
	if not _queue.is_empty():
		_show(_queue.pop_front())


## Tail tip in body coordinates: under the bubble's left third.
func _tip_for(body_size: Vector2) -> Vector2:
	return Vector2(minf(body_size.x * 0.28, 90.0), body_size.y + TAIL_LEN)


## The node's origin is the speaker on screen; the body hangs above it, kept inside the screen.
func _place(delta: float) -> void:
	if robot == null:
		return
	var camera := get_viewport().get_camera_3d()
	var screen := get_viewport().get_visible_rect().size
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, robot.rotation.y)
	var speaker := robot.global_position + Vector3(0, 0.12, 0)  # top-centre of the shell (the LED screen); fixed, so squash never moves it
	if camera == null or camera.is_position_behind(speaker):
		visible = false
		return
	var target := camera.unproject_position(speaker)
	if _snap:
		_anchor = target
		_snap = false
	else:
		_anchor = _anchor.lerp(target, 1.0 - exp(-FOLLOW * delta))
	position = _anchor.round()
	var tip := _tip_for(_body.size)
	var left := -tip.x
	left = clampf(position.x + left, MARGIN, maxf(screen.x - MARGIN - _body.size.x, MARGIN)) - position.x
	var top := clampf(position.y - tip.y, MARGIN, screen.y) - position.y
	_tip_local = Vector2(-left, -top)
	_body.position = (Vector2(left, top) + Vector2(0.0, sin(_time * 3.1) * 2.5)).round()  # tiny idle bob, whole pixels
	_body.pivot_offset = _tip_local
	_body.rotation = TILT  # fixed tilt: the text never wobbles
	_body.queue_redraw()


func _paint() -> void:
	var rect := Rect2(Vector2.ZERO, _body.size)
	var points := _shape.outline(rect)
	# smooth crookedness: a low-frequency push, so the edges are not straight
	for i in points.size():
		var p := points[i]
		points[i] = p + Vector2(sin(p.y * 0.07 + 1.3), cos(p.x * 0.05 + 0.4)) * 2.2
	# zig-zag lightning tail on the bottom edge, from the base near the tip down to the speaker
	var bx := clampf(_tip_local.x, 36.0, rect.size.x - 36.0)
	var y := rect.end.y - 2.0
	var l := TAIL_LEN + 2.0
	var tail := PackedVector2Array([
		Vector2(bx + TAIL_HALF, y), Vector2(bx + 2.0, y + l * 0.42), Vector2(bx + TAIL_HALF + 2.0, y + l * 0.42),
		_tip_local,
		Vector2(bx - 12.0, y + l * 0.58), Vector2(bx - TAIL_HALF - 6.0, y + l * 0.58), Vector2(bx - TAIL_HALF, y)])
	var at := -1
	for i in points.size():
		if points[i].y >= rect.end.y - 4.0 and points[i].x > bx + TAIL_HALF:
			at = i  # last bottom-edge point right of the tail (the outline walks the bottom leftwards)
	var out := PackedVector2Array()
	for i in points.size():
		out.append(points[i])
		if i == at:
			out.append_array(tail)
	_shape.paint_points(_body.get_canvas_item(), out, Rect2(Vector2.ZERO, _body.size + Vector2(0, TAIL_LEN)))
