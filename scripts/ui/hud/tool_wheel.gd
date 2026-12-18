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

const ORDER := [&"agua", &"desengordurante", &"cortador", &"secador", &"thinner", &"cera"]  # clockwise from the top: up, upper-right, lower-right, lower-left, upper-left (human: the most used ones next to Água)
const STEP := TAU / 6.0  ## angle of one slice (6 products: the Secador joined)
const OUTER := 300.0  ## roomy: every label sits well inside its slice (human)
const INNER := 140.0
const GAP := 0.06  ## rad between slices

var robot: Robot

var _open := false
var _scale := 0.0          ## drawn scale of the wheel (tweened)
## Tank capacity per product in litres, shown as "0,6 / 1 L" (upgrades will raise it later)
const TANK_CAP := {&"agua": [500.0, "ml"], &"desengordurante": [500.0, "ml"], &"cera": [250.0, "g"], &"thinner": [250.0, "ml"]}  ## default capacity + unit; upgrades add +250 later (human)
const LOCK := preload("res://assets/skins/hd/icons/lock.svg")  ## Phosphor: a tool not bought yet (Oficina)
var _tween: Tween
var _hover := -1
var _pop: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   ## spring 0..1 per slice
var _pop_v: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _spin := 0.0           ## mower icon angle (it turns while pointed)
var _air_t := 0.0          ## dryer icon: the phase of its flowing air waves
var _spin_w := 0.0
var _spin_product := &""   ## last product seen, so only a change to / from the mower kicks the spin
var _pill_bump := 0.0      ## pill squash when the product changes
## Callout of the pointed slice (its two actions): pop spring, angle spring that follows the selection.
var _co := 0.0
var _co_v := 0.0
var _co_ang := 0.0
var _co_ang_v := 0.0
var _co_slice := -1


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
	_tick_callout(delta)
	_pill_bump = move_toward(_pill_bump, 0.0, delta * 3.0)
	# the mower icon turns only for the mower itself (human: it spun on every tool change): while its
	# slice is pointed, while the robot mows, and a kick when it becomes or stops being the tool
	if robot.product != _spin_product:
		if &"cortador" in [robot.product, _spin_product] and _spin_product != &"":
			_spin_w = 14.0  # spins up at once, then coasts down (follow-through)
		_spin_product = robot.product
	var w := 7.0 if (_open and _hover >= 0 and ORDER[_hover] == &"cortador") or robot.mowing else 0.0
	_spin_w = lerpf(_spin_w, w, 1.0 - exp(-(4.0 if w > _spin_w else 1.5) * delta))
	_spin = fposmod(_spin + _spin_w * delta, TAU)
	_air_t = fposmod(_air_t + delta, 100.0)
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
	if not robot.items.get(id, false):
		RobotSpeech.say("%s trancado! Tem na Oficina." % DirtKinds.PRODUCTS[id][0] if id in Economy.BUYABLE_TOOLS else "Sem %s!" % DirtKinds.PRODUCTS[id][0])
		return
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
		# texts sit still (human: "os textos a gente não precisa animar"); only the slice and icon pop
		var centre := off + Vector2.from_angle(mid) * (INNER + OUTER) * 0.5
		var ink := HudStyle.INK if hover else HudStyle.PAPER
		var tank := DirtKinds.has_tank(id)
		if not tank:
			centre.y += 13.0  # no % line (the mower spends nothing): icon and name sit centred
		else:
			centre.y -= 8.0  # three lines (name, capacity, %): lift the stack a little
		# icons always in their product colour (human); a touch deeper on the white hovered slice to keep contrast
		_icon(id, centre + Vector2(0, -26), col.darkened(0.12 * clampf(p, 0.0, 1.0)) if owned else Color(col, HudStyle.LOCKED_ALPHA), 1.0 + p * 0.15, _icon_t() if hover and owned else -1.0)  # only the pointed slice animates
		if not owned:  # locked (DS rule): its own colours at ~38%, a small padlock, "···" instead of name / capacity / %
			draw_texture_rect(LOCK, Rect2(centre + Vector2(8, -36), Vector2(24, 24)), false, Color(ink, 0.95))
		var name: String = info[0] if owned else "···"
		var fs := 26 if name.length() <= 8 else 20
		var tw := HudStyle.TITLE_FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(HudStyle.TITLE_FONT, centre + Vector2(-tw * 0.5, 18), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		if not tank or not owned:
			continue
		# name, then the tank capacity, then the % (human: "nome, capacidade e porcentagem embaixo")
		var cap: Array = TANK_CAP.get(id, [500.0, "ml"])
		var cap_s := "%d %s" % [roundi(float(robot.tank_cap.get(id, cap[0]))), cap[1]]  # Oficina tanks grow it
		var cw := HudStyle.TITLE_FONT.get_string_size(cap_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x  # bolder (human: "tá bem fininho")
		draw_string(HudStyle.TITLE_FONT, centre + Vector2(-cw * 0.5, 39), cap_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(ink, 0.8))
		var pct := "%d%%" % roundi(float(robot.tanks.get(id, 0.0)) / robot.water_max * 100.0)
		var pw := HudStyle.TITLE_FONT.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x  # bolder: easy to read (human)
		draw_string(HudStyle.TITLE_FONT, centre + Vector2(-pw * 0.5, 62), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(ink, 0.85))
	draw_set_transform(Vector2.ZERO)
	_draw_callout(c)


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


## Clock of the animated icons (s); IconAnim has the loops.
func _icon_t() -> float:
	return Time.get_ticks_msec() * 0.001


## The product icons (the same shapes the robot's top screen lights up). at = IconAnim clock (s), or
## -1 for the still pose (wheel slices that are not pointed).
func _icon(id: StringName, p: Vector2, color: Color, k: float, at := -1.0) -> void:
	var anim := at >= 0.0
	match id:
		&"agua":  # the drop hops: rises and stretches, falls, squashes on landing and wobbles back
			var w := IconAnim.water(IconAnim.phase(at, IconAnim.WATER_S)) if anim else Vector2.ZERO
			var sc := Vector2(1.0 - w.y * 0.7, 1.0 + w.y)
			var base := Vector2(0, 16)  # scaled about the drop's bottom
			var tr := func(v: Vector2) -> Vector2: return p + (base + (v - base) * sc + Vector2(0, -w.x * 33.0)) * k
			var d := PackedVector2Array()
			for j in 28:  # round body from one tangent point to the other, then the tip
				var a := lerpf(-0.33, PI + 0.33, j / 27.0)
				d.append(tr.call(Vector2(0, 5) + Vector2(cos(a), sin(a)) * 11.0))
			d.append(tr.call(Vector2(0, -17)))
			draw_colored_polygon(d, color)
		&"desengordurante":  # three filled soap bubbles: each pops in, wobbles, swells and pops
			var bub := [[Vector2(-5, 4), 8.5], [Vector2(8, -3), 6.0], [Vector2(-1, -12), 4.0]]
			for i in 3:
				var u := IconAnim.phase(at, IconAnim.BUBBLE_S, i * 0.37) if anim else 0.4
				var s := IconAnim.bubble(u)
				var c: Vector2 = p + (bub[i][0] + Vector2(0, -u * 2.0 if anim else 0.0)) * k  # drifts up a touch
				if s > 0.01:
					draw_circle(c, bub[i][1] * s * k, color)
				var ring := IconAnim.bubble_ring(u) if anim else -1.0
				if ring >= 0.0:
					draw_arc(c, bub[i][1] * (1.0 + ring * 0.6) * k, 0.0, TAU, 20, Color(color, 1.0 - ring), 1.6 * k, true)
		&"thinner":  # a filled squeeze bottle with a spout: squeezed in, a drop spurts out, it springs back
			var u := IconAnim.phase(at, IconAnim.THINNER_S) if anim else 0.9
			var sx := IconAnim.squeeze(u)
			var sc := Vector2(sx, 1.0 + (1.0 - sx) * 0.6)
			var base := Vector2(0, 16)  # squashed about the bottle's bottom
			for r: Rect2 in [Rect2(-10, -6, 20, 22), Rect2(2, -11, 7, 5), Rect2(4, -17, 3, 6)]:
				var q := PackedVector2Array()
				for v: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
					q.append(p + (base + (v - base) * sc) * k)
				draw_colored_polygon(q, color)
			var dr := IconAnim.thinner_drop(u) if anim else Vector2.ZERO
			if dr.y > 0.01:
				var tip := base + (Vector2(5.5, -17.0) - base) * sc
				var x := dr.x
				var dp := p + (tip + Vector2(11.0 * x, -(14.0 * x - 20.0 * x * x))) * k  # up and out, then down
				var dsz := 2.8 * dr.y * k
				draw_circle(dp, dsz, color)
				# its tail trails back along the flight
				var back := Vector2(-11.0, 14.0 - 40.0 * x).normalized()
				draw_colored_polygon(PackedVector2Array([dp + back.orthogonal() * dsz, dp + back * dsz * 2.4, dp - back.orthogonal() * dsz]), color)
		&"cera":  # a plump four-point star with curved sides; it breathes and two little stars twinkle by it
			var u := IconAnim.phase(at, IconAnim.STAR_S) if anim else 0.0
			var pulse := 1.0 - 0.07 * (0.5 - 0.5 * cos(u * TAU)) if anim else 1.0
			var s := PackedVector2Array()
			for j in 48:
				var t := j * TAU / 48.0
				var cx := cos(t)
				var cy := sin(t)
				# superellipse |x|^0.62 + |y|^0.62 = 1
				s.append(p + Vector2(signf(cx) * pow(absf(cx), 2.0 / 0.62), signf(cy) * pow(absf(cy), 2.0 / 0.62)) * 16.0 * pulse * k)
			draw_colored_polygon(s, color)
			if anim:
				for i in 2:
					var tw := IconAnim.twinkle(IconAnim.phase(at, IconAnim.STAR_S, 0.15 + i * 0.5))
					if tw > 0.12:  # a tinier star is a sub-pixel polygon: triangulation failed (log spam)
						var sc: Vector2 = p + ([Vector2(14, -12), Vector2(-13, 11)][i] as Vector2) * k
						var st := PackedVector2Array()
						for j in 8:
							var a := j * TAU / 8.0 + PI * 0.5
							st.append(sc + Vector2(cos(a), sin(a)) * (6.0 if j % 2 == 0 else 1.6) * tw * k)
						draw_colored_polygon(st, color)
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
		&"secador":
			# a hair dryer (round back, tapered barrel, nozzle, angled handle) and warm air: wavy lines
			# whose wave flows out along them (a travelling sine); the lines themselves stay put (human)
			var o := p + Vector2(-3, 0) * k
			draw_circle(o + Vector2(-6, -5) * k, 8.5 * k, color)
			draw_colored_polygon(PackedVector2Array([o + Vector2(-6, -13.5) * k, o + Vector2(7, -10.5) * k,
				o + Vector2(7, 0.5) * k, o + Vector2(-6, 3.5) * k]), color)
			draw_rect(Rect2(o + Vector2(6, -11.5) * k, Vector2(4, 13) * k), color)
			draw_colored_polygon(PackedVector2Array([o + Vector2(-11, 0) * k, o + Vector2(-3, 0) * k,
				o + Vector2(-5, 15) * k, o + Vector2(-12.5, 14) * k]), color)
			draw_circle(o + Vector2(-8.7, 14.6) * k, 3.8 * k, color)
			for j in 3:
				var y := (-9.0 + j * 4.5) * k
				var pts := PackedVector2Array()
				for s in 13:
					var u := s / 12.0
					var amp := 1.6 * k * smoothstep(0.0, 0.25, u)  # calm at the nozzle, wavier out
					pts.append(o + Vector2((13.0 + u * 11.0) * k, y + sin(u * TAU * 1.2 - _air_t * 9.0 + j * 1.3) * amp))
				draw_polyline(pts, color, 2.2 * k, true)


func _draw_pill(view: Vector2) -> void:
	var info: Array = DirtKinds.PRODUCTS[robot.product]
	var name: String = info[0]
	if robot.product == &"desengordurante" and robot.get(&"soap_kind") == &"plus":
		name = "Sabão Plus"  # the antiallergic soap is the one in the tank
	var col: Color = info[1]
	var fs := 30
	var tw := HudStyle.TITLE_FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var squash := sin(_pill_bump * PI) * 0.12
	var squash_s := 1.0 + squash
	# bottom-left (human): a round badge like the wheel's, the tool icon inside a circle, its name on a pill tucked behind it
	var d := 84.0 * squash_s
	var cc := Vector2(HudStyle.SAFE + 42.0, view.y - HudStyle.SAFE - 42.0)
	var pw := tw + 38.0
	var pill := Rect2(cc + Vector2(0.0, -26.0), Vector2(pw + 42.0, 52.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = HudStyle.PAPER
	sb.set_corner_radius_all(26)
	sb.shadow_color = Color(HudStyle.NIGHT, 0.18)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	draw_style_box(sb, pill)
	draw_string(HudStyle.TITLE_FONT, Vector2(cc.x + 52.0, cc.y + 11.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HudStyle.INK)
	draw_circle(cc + Vector2(0, 3), d * 0.5 + 2.0, Color(HudStyle.NIGHT, 0.16))  # soft shadow
	draw_circle(cc, d * 0.5, HudStyle.PAPER)
	draw_arc(cc, d * 0.5 - 3.0, 0.0, TAU, 48, Color(col, 0.9), 4.0, true)  # the product-coloured rim
	_icon(robot.product, cc, col, 0.95, _icon_t())


func _pad() -> bool:
	return not Input.get_connected_joypads().is_empty()


## Callout springs: it pops (overshoot) while a slice is pointed, and its angle follows the selection
## with a soft spring; a new slice re-pops it from small (anticipation dip, then out past full).
func _tick_callout(delta: float) -> void:
	var want := 1.0 if _open and _hover >= 0 and _scale > 0.6 else 0.0
	if _hover >= 0 and _hover != _co_slice:
		if _co_slice < 0 or _co < 0.05:
			_co_ang = -PI * 0.5 + _hover * STEP  # first show: born at its slice
		else:
			pass  # no dip: the text does not bounce (human)
		_co_slice = _hover
	_co_v += ((want - _co) * 260.0 - _co_v * 32.0) * delta  # critically damped: eases in, no ringing text
	_co = clampf(_co + _co_v * delta, -0.1, 1.35)
	if _co_slice >= 0:
		var target := -PI * 0.5 + _co_slice * STEP
		_co_ang_v += (wrapf(target - _co_ang, -PI, PI) * 170.0 - _co_ang_v * 19.0) * delta
		_co_ang += _co_ang_v * delta


## The pointed slice's two actions in a small dark bubble just outside the wheel, like the pad:
## SQUARE on the left, CIRCLE on the right. Slides out from the slice as it pops; kept on screen.
func _draw_callout(c: Vector2) -> void:
	if _co <= 0.02 or _co_slice < 0:
		return
	var acts: Array = DirtKinds.ACTIONS.get(ORDER[_co_slice], ["Limpar", "", "", ""])
	# rows stacked (human): the circle action, then the square one; [button, name, hint]
	var rows: Array = [[&"circle", acts[0], acts[2]]]
	if str(acts[1]) != "":
		rows.append([&"square", acts[1], acts[3]])
	const W := 290.0   ## fixed width, the same for every tool (human)
	const ROW := 50.0
	const PAD := 12.0
	const FS := 22
	const HS := 15
	var h := PAD * 2.0 + ROW * rows.size()
	var k := clampf(_co, 0.0, 1.35)
	var dir := Vector2.from_angle(_co_ang)
	# the bubble's near edge sits just past the ring: reach along dir to the box edge
	var reach := minf(W * 0.5 / maxf(absf(dir.x), 0.001), h * 0.5 / maxf(absf(dir.y), 0.001))
	var slide := (1.0 - clampf(k, 0.0, 1.0)) * -46.0  # slides out from the slice
	var centre := c + dir * ((OUTER + 18.0) * _scale + 16.0 + reach + slide)
	var view := get_viewport_rect().size
	centre.x = clampf(centre.x, W * 0.5 + 12.0, view.x - W * 0.5 - 12.0)
	centre.y = clampf(centre.y, h * 0.5 + 12.0, view.y - h * 0.5 - 12.0)
	# squash and stretch with the pop speed (wider while it shoots out, taller as it settles)
	var st := 0.0  # no squash on the text bubble (human: texts do not animate)
	draw_set_transform(centre, 0.0, Vector2(k * (1.0 + st), k * (1.0 - st)))
	var rect := Rect2(Vector2(-W * 0.5, -h * 0.5), Vector2(W, h))
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(HudStyle.NIGHT, 0.18)
	shadow.set_corner_radius_all(22)
	draw_style_box(shadow, Rect2(rect.position + Vector2(0, 5), rect.size))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(HudStyle.NIGHT, 0.86)
	box.set_corner_radius_all(22)
	box.anti_aliasing = true
	draw_style_box(box, rect)
	var fam := _pad_family()
	for i in rows.size():
		var it: Array = rows[i]
		var y := -h * 0.5 + PAD + ROW * (float(i) + 0.5)
		var ix := -W * 0.5 + PAD + 20.0
		if fam == &"":
			var tex: Texture2D = load("res://assets/ui/prompts/%s.svg" % ("keyboard_space" if it[0] == &"circle" else "keyboard_x"))
			if tex:
				draw_texture_rect(tex, Rect2(Vector2(ix - 17.0, y - 17.0), Vector2(34, 34)), false)
		else:
			_draw_face_diamond(Vector2(ix, y), it[0], fam)
		var tx := ix + 30.0
		var tw := W * 0.5 - PAD - tx
		draw_string(HudStyle.TITLE_FONT, Vector2(tx, y - 2.0), it[1], HORIZONTAL_ALIGNMENT_LEFT, tw, FS, HudStyle.PAPER)
		draw_string(HudStyle.BODY_FONT, Vector2(tx, y + 17.0), it[2], HORIZONTAL_ALIGNMENT_LEFT, tw, HS, Color(HudStyle.PAPER, 0.72))
		if i < rows.size() - 1:
			draw_line(Vector2(-W * 0.5 + PAD, y + ROW * 0.5), Vector2(W * 0.5 - PAD, y + ROW * 0.5), Color(HudStyle.PAPER, 0.12), 1.0, true)
	draw_set_transform(Vector2.ZERO)


## The four face buttons as a small diamond of dots with `which` (&"circle" = right, &"square" = left)
## filled, like the d-pad prompts (works for every pad); the pad's own symbol inside the filled dot.
func _draw_face_diamond(at: Vector2, which: StringName, fam: StringName) -> void:
	const OFF := 11.0
	const R := 5.0
	const RF := 8.0
	var dots := {&"triangle": Vector2(0, -OFF), &"circle": Vector2(OFF, 0), &"cross": Vector2(0, OFF), &"square": Vector2(-OFF, 0)}
	for key: StringName in dots:
		if key != which:
			draw_circle(at + dots[key], R, Color(HudStyle.PAPER, 0.28), true, -1.0, true)
	var p: Vector2 = at + dots[which]
	draw_circle(p, RF, HudStyle.PAPER, true, -1.0, true)
	var ink := HudStyle.NIGHT
	if fam == &"ps":
		if which == &"circle":
			draw_arc(p, 4.0, 0.0, TAU, 20, ink, 1.6, true)
		else:
			draw_rect(Rect2(p - Vector2(3.6, 3.6), Vector2(7.2, 7.2)), ink, false, 1.6)
	else:
		var letter := "B" if which == &"circle" else "X"
		var fs := 12
		var sz := HudStyle.TITLE_FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(HudStyle.TITLE_FONT, p + Vector2(-sz.x * 0.5, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## For renders/tests: &"ps", &"xbox" or &"keys" overrides the detected pad.
var force_pad_family := &""


## &"ps", &"xbox" (any other pad shows Xbox letters) or &"" with no pad (keyboard keys).
func _pad_family() -> StringName:
	if force_pad_family != &"":
		return &"" if force_pad_family == &"keys" else force_pad_family
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return &""
	var name := Input.get_joy_name(pads[0]).to_lower()
	if not name.contains("xbox"):
		for key: String in ["dualsense", "dualshock", "playstation", "sony", "ps4", "ps5", "ps3"]:
			if name.contains(key):
				return &"ps"
	return &"xbox"
