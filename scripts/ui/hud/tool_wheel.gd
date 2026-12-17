class_name ToolWheel
extends Control
## The L1 product wheel (human): hold L1 (Tab), point the left stick (or WASD) at a product, release
## to pick it; keys 1-5 pick directly. What the mop carries: DirtKinds.PRODUCTS (água, sabão,
## thinner, cera, cortador). While open the robot stands still (Robot.wheel_open).
## Look (human: "um donut grande, o robô no centro"): a big HUD-style donut (paper white, soft drop
## shadow, Kanit labels) drawn AROUND the robot on screen, the hole shows the robot, whose top screen
## previews the pointed product's icon (Robot.preview_product). Each slice: icon, name, tank %.
## Closed, a small pill at the bottom-right shows the current product.
## Animation (Disney): pops open with overshoot, the pointed slice springs out and fills with the
## product colour, closes with a tiny anticipation grow before it shrinks away.

const ORDER := [&"agua", &"desengordurante", &"cortador", &"thinner", &"cera"]  # clockwise from the top: up, upper-right, lower-right, lower-left, upper-left (human: the most used ones next to Água)
const STEP := TAU / 5.0  ## angle of one slice
const OUTER := 300.0  ## roomy: every label sits well inside its slice (human)
const INNER := 140.0
const GAP := 0.06  ## rad between slices

var robot: Robot

var _open := false
var _scale := 0.0          ## drawn scale of the wheel (tweened)
var _tween: Tween
var _hover := -1
var _pop: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]   ## spring 0..1 per slice
var _pop_v: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _spin := 0.0           ## mower icon angle (it turns while pointed)
var _spin_w := 0.0
var _pill_bump := 0.0      ## pill squash when the product changes


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if robot == null:
		return
	var held := InputMap.has_action(GameInput.TOOL_WHEEL) and Input.is_action_pressed(GameInput.TOOL_WHEEL)
	if held and not _open:
		_set_open(true)
	elif not held and _open:
		if _hover >= 0:
			_pick(ORDER[_hover])
		_set_open(false)
	if _open:
		# the left stick (or the move keys) picks; the robot stands still meanwhile (human)
		var v := Input.get_vector(GameInput.MOVE_LEFT, GameInput.MOVE_RIGHT, GameInput.MOVE_FORWARD, GameInput.MOVE_BACK)
		if v.length() > 0.45:
			var a := fposmod(atan2(v.x, -v.y) + STEP * 0.5, TAU)  # 0 = up, then clockwise
			_hover = int(a / STEP) % ORDER.size()
		robot.preview_product = ORDER[_hover] if _hover >= 0 else robot.product
	# springy slices (stiff, a little bouncy: overshoot and settle)
	for i in ORDER.size():
		var want := 1.0 if _open and i == _hover else 0.0
		_pop_v[i] += ((want - _pop[i]) * 300.0 - _pop_v[i] * 20.0) * delta
		_pop[i] += _pop_v[i] * delta
	_pill_bump = move_toward(_pill_bump, 0.0, delta * 3.0)
	# the mower icon turns while pointed (spins up, coasts down) and while the robot mows
	var w := 7.0 if (_open and _hover >= 0 and ORDER[_hover] == &"cortador") or robot.mowing else 0.0
	_spin_w = lerpf(_spin_w, w, 1.0 - exp(-(4.0 if w > _spin_w else 1.5) * delta))
	_spin = fposmod(_spin + _spin_w * delta, TAU)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if robot == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = (event as InputEventKey).keycode
	if k >= KEY_1 and k < KEY_1 + ORDER.size():
		_pick(ORDER[k - KEY_1])
		get_viewport().set_input_as_handled()


func _set_open(on: bool) -> void:
	_open = on
	robot.wheel_open = on
	if not on:
		robot.preview_product = &""
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if on:
		_hover = ORDER.find(robot.product)
		_tween.tween_property(self, "_scale", 1.0, 0.3).from(0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		# anticipation: a small grow, then shrink away
		_tween.tween_property(self, "_scale", 1.05, 0.06).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "_scale", 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


func _pick(id: StringName) -> void:
	if robot.product != id and robot.items.get(id, false):
		robot.product = id
		_pill_bump = 1.0


func _draw() -> void:
	if robot == null:
		return
	var view := get_viewport_rect().size
	_draw_pill(view)
	if _scale <= 0.01:
		return
	# always the centre of the screen (human: "abre o anel no centro da tela")
	var c := view * 0.5
	draw_set_transform(c, 0.0, Vector2.ONE * _scale)
	# soft shadow under the whole ring (same drop shadow as the HUD cards)
	_ring(Vector2(0, 8), INNER - 4.0, OUTER + 6.0, -PI, PI, Color(HudStyle.NIGHT, 0.16))
	# one whole see-through dark ring, never cut into slices; the pointed slice turns white (human)
	_ring(Vector2.ZERO, INNER, OUTER, -PI, PI, Color(HudStyle.NIGHT, 0.62))
	for i in ORDER.size():
		var id: StringName = ORDER[i]
		var info: Array = DirtKinds.PRODUCTS[id]
		var owned: bool = robot.items.get(id, false)
		var col: Color = info[1]
		var mid := -PI * 0.5 + i * STEP
		var p := clampf(_pop[i], -0.2, 1.3)
		var off := Vector2.ZERO
		var outer := OUTER + maxf(p, 0.0) * 18.0  # the painted slice swells out past the ring
		var hover := i == _hover
		if hover or p > 0.02:
			_ring(off, INNER - maxf(p, 0.0) * 6.0, outer, mid - STEP * 0.5, mid + STEP * 0.5, Color(HudStyle.PAPER if owned else HudStyle.TRACK, clampf(p, 0.0, 1.0)))
		# a thin product-coloured lip on the inner edge (each slice's colour at a glance)
		_ring(off, INNER, INNER + 7.0, mid - STEP * 0.5 + GAP, mid + STEP * 0.5 - GAP, col)
		var centre := off + Vector2.from_angle(mid) * (INNER + outer) * 0.5
		var ink := HudStyle.INK if hover else HudStyle.PAPER
		var tank := DirtKinds.has_tank(id)
		if not tank:
			centre.y += 13.0  # no % line (the mower spends nothing): icon and name sit centred
		# icons always in their product colour (human); a touch deeper on the white hovered slice to keep contrast
		_icon(id, centre + Vector2(0, -26), col.darkened(0.12 * clampf(p, 0.0, 1.0)) if owned else HudStyle.TRACK, 1.0 + p * 0.15)
		var name: String = info[0] if owned else "?"
		var fs := 26 if name.length() <= 8 else 20
		var tw := HudStyle.TITLE_FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(HudStyle.TITLE_FONT, centre + Vector2(-tw * 0.5, 18), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		if not tank:
			continue
		var pct := "%d%%" % roundi(robot.tanks.get(id, 0.0) / robot.water_max * 100.0)
		var pw := HudStyle.TITLE_FONT.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x  # bolder: easy to read (human)
		draw_string(HudStyle.TITLE_FONT, centre + Vector2(-pw * 0.5, 44), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(ink, 0.85))
	draw_set_transform(Vector2.ZERO)


## An annulus slice from angle a0 to a1 (rad), filled (a thick arc: a full ring as one polygon
## does not triangulate).
func _ring(o: Vector2, r0: float, r1: float, a0: float, a1: float, color: Color) -> void:
	# filled band from edge-sharing quads: a thick draw_arc leaves a visible cut where a full
	# circle starts and ends (human: "a roda não tá fechando, tem um corte")
	var n := maxi(int((a1 - a0) / 0.05), 8)
	var cols := PackedColorArray([color, color, color, color])
	for i in n:
		var u0 := lerpf(a0, a1, float(i) / n)
		var u1 := lerpf(a0, a1, float(i + 1) / n)
		var d0 := Vector2(cos(u0), sin(u0))
		var d1 := Vector2(cos(u1), sin(u1))
		draw_primitive(PackedVector2Array([o + d0 * r0, o + d0 * r1, o + d1 * r1, o + d1 * r0]), cols, PackedVector2Array())
	# soft anti-aliased rims on both edges
	var rim := Color(color, color.a * 0.5)
	draw_arc(o, r1, a0, a1, n, rim, 1.2, true)
	draw_arc(o, r0, a0, a1, n, rim, 1.2, true)


## The product icons (the same shapes the robot's top screen lights up).
func _icon(id: StringName, p: Vector2, color: Color, k: float) -> void:
	match id:
		&"agua":
			draw_circle(p + Vector2(0, 5) * k, 11.0 * k, color)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-9.5, 0) * k, p + Vector2(0, -17) * k, p + Vector2(9.5, 0) * k]), color)
		&"desengordurante":  # three filled soap bubbles
			draw_circle(p + Vector2(-5, 4) * k, 8.5 * k, color)
			draw_circle(p + Vector2(8, -3) * k, 6.0 * k, color)
			draw_circle(p + Vector2(-1, -12) * k, 4.0 * k, color)
		&"thinner":  # a filled solvent can with a spout
			draw_rect(Rect2(p + Vector2(-10, -6) * k, Vector2(20, 22) * k), color)
			draw_rect(Rect2(p + Vector2(2, -11) * k, Vector2(7, 5) * k), color)
			draw_rect(Rect2(p + Vector2(4, -17) * k, Vector2(3, 6) * k), color)
		&"cera":  # a plump four-point star with curved sides
			var s := PackedVector2Array()
			for j in 48:
				var t := j * TAU / 48.0
				var cx := cos(t)
				var cy := sin(t)
				# superellipse |x|^0.62 + |y|^0.62 = 1
				s.append(p + Vector2(signf(cx) * pow(absf(cx), 2.0 / 0.62), signf(cy) * pow(absf(cy), 2.0 / 0.62)) * 16.0 * k)
			draw_colored_polygon(s, color)
		&"cortador":  # a three-blade mower rotor around a round hub (same as the top screen)
			for b in 3:
				var a := _spin + b * TAU / 3.0
				var d := Vector2.from_angle(a)
				var n := d.orthogonal()
				# swept blade: wide at the root, thin tip trailing behind the turn
				draw_colored_polygon(PackedVector2Array([
					p + (d * 4.0 + n * 4.5) * k, p + (d * 17.0 + n * 1.5) * k,
					p + (d * 18.0 - n * 2.5) * k, p + (d * 4.0 - n * 4.0) * k]), color)
			draw_circle(p, 6.0 * k, color)


func _draw_pill(view: Vector2) -> void:
	var info: Array = DirtKinds.PRODUCTS[robot.product]
	var name: String = info[0]
	var col: Color = info[1]
	var fs := 30
	var tw := HudStyle.TITLE_FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var squash := sin(_pill_bump * PI) * 0.12
	var ps := Vector2(tw + 92.0, 58.0) * Vector2(1.0 + squash, 1.0 - squash)
	# under the top-left card, left-aligned with it (human: "na esquerda embaixo do nosso painelzinho")
	var pc := view - Vector2(HudStyle.SAFE + ps.x * 0.5, 150.0)
	var hud := get_parent() as CleanHud
	if hud and hud.card:
		var cr := hud.card.get_global_rect()
		pc = Vector2(cr.position.x + ps.x * 0.5, cr.end.y + 16.0 + ps.y * 0.5)
	var pr := Rect2(pc - ps * 0.5, ps)
	var sb := StyleBoxFlat.new()
	sb.bg_color = HudStyle.PAPER
	sb.set_corner_radius_all(29)
	sb.shadow_color = Color(HudStyle.NIGHT, 0.18)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	draw_style_box(sb, pr)
	_icon(robot.product, pr.position + Vector2(32, ps.y * 0.5 + 2), col, 0.85)
	draw_string(HudStyle.TITLE_FONT, pr.position + Vector2(58, ps.y * 0.5 + 11), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HudStyle.INK)
