class_name HudStyle
extends RefCounted
## Color, font and box tokens of the game HUD, after the Vivicos Golf UI (white paper cards with a
## soft bottom gradient and a solid drop shadow, Kanit titles, Rubik body), in the Vivicobô palette:
## brand purple + vinyl-toy pastels. Sizes are 1920x1080 screen px.

const PURPLE := Color("#7a55ee")
const PURPLE_DEEP := Color("#5636bd")
const LAVENDER := Color("#ece6ff")
const MINT := Color("#5fd3a2")
const MINT_SOFT := Color("#ddf6ea")
const WATER := Color("#45b4f5")
const PEACH := Color("#ff9a76")
const PAPER := Color("#ffffff")
const PAPER_LOW := Color("#f1ecfb")
const TRACK := Color("#e7e2f2")
const INK := Color("#353246")
const INK_SOFT := Color("#7d7893")
const NIGHT := Color("#1d1535")
## Rarity (gacha boxes): comum grey, raro blue, épico purple, lendário gold.
const RARITY := {&"comum": Color("#b3aec8"), &"raro": Color("#45b4f5"), &"epico": Color("#9b6cff"), &"lendario": Color("#ffc414")}
const SAFE := 32.0
## Layout tokens (one place for every screen; no per-screen magic numbers):
const MENU_INSET := 56.0   ## SAFE + 24: a menu card's distance from the screen edge (main menu)
const TAB_TOP := 40.0      ## SAFE + 8: the tab strip's distance from the top edge
const PANEL_GAP := 28.0    ## between two cards side by side (pause + contract)
const ROW_GAP := 6.0       ## between list rows inside a card
const LOCKED_ALPHA := 0.38  ## a locked thing keeps its own colours at this opacity (+ a small padlock): readable on idle and focus backgrounds

const TITLE_FONT: FontFile = preload("res://assets/skins/hd/fonts/kanit/Kanit-ExtraBoldItalic.ttf")
const BODY_FONT: FontFile = preload("res://assets/skins/hd/fonts/rubik/Rubik-Variable.ttf")


static func title(text: String, size: int, color: Color) -> Label:
	return _label(text, TITLE_FONT, size, color)


static func body(text: String, size: int, color: Color, weight := 500) -> Label:
	var f := FontVariation.new()
	f.base_font = BODY_FONT
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return _label(text, f, size, color)


## Every panel and bar of the HUD is a Squircle: superellipse corners, feathered (anti-aliased) edge.
static func box(color: Color, radius: int, pad_x := 0, pad_y := 0) -> Squircle:
	var s := Squircle.new()
	s.top = color
	s.bottom = color
	s.radius = radius
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


## Card paper: white fading to PAPER_LOW at the bottom, with a solid drop shadow.
static func paper(radius := 28, pad_x := 28, pad_y := 22) -> Squircle:
	var s := box(PAPER, radius, pad_x, pad_y)
	s.bottom = PAPER_LOW
	s.shadow = Color(NIGHT, 0.3)
	return s


## A PanelContainer that never takes the mouse.
static func panel(style: StyleBox) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func stack(vertical: bool, separation: int) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override(&"separation", separation)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


## The one UI shape: a rectangle with squircle corners, a vertical color gradient, an optional solid
## drop shadow and an optional speech-bubble tail that is part of the same outline (so there is one
## shadow under the whole thing). Edges fade over AA px.
class Squircle extends StyleBox:
	const EXPONENT := 3.4      ## superellipse exponent (2 = plain circle)
	const EXTENT := 1.3        ## a squircle corner needs more length than a circle of equal look
	const STEPS := 14          ## points per corner
	const AA := 1.3
	const SHADOW_OFFSET := Vector2(6, 10)  ## down and a little to the right
	const TIP_ROUND := 22.0    ## cut on each side of the tail tip

	var top := Color.WHITE
	var bottom := Color.WHITE
	var radius := 24.0
	var shadow := Color.TRANSPARENT
	var join_round := 14.0      ## fillet where the tail meets the card (0 = straight corner)

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		paint(to_canvas_item, rect)

	## tip = null: no tail. Otherwise the tail leaves the top or bottom edge (whichever faces it).
	func paint(item: RID, rect: Rect2, tip: Variant = null, tail_half := 28.0) -> void:
		if rect.size.x < 1.0 or rect.size.y < 1.0:
			return
		var points := outline(rect, tip, tail_half)
		if shadow.a > 0.0:
			_fill(item, Transform2D(0.0, SHADOW_OFFSET) * points, rect, shadow, shadow)
		_fill(item, points, rect, top, bottom)

	## Any outline (e.g. a wobbly speech bubble): shadow, then the gradient fill.
	func paint_points(item: RID, points: PackedVector2Array, bounds: Rect2) -> void:
		if shadow.a > 0.0:
			_fill(item, Transform2D(0.0, SHADOW_OFFSET) * points, bounds, shadow, shadow)
		_fill(item, points, bounds, top, bottom)

	## Clockwise on screen, starting at the top-left corner.
	func outline(rect: Rect2, tip: Variant = null, tail_half := 28.0) -> PackedVector2Array:
		var r := minf(radius * EXTENT, minf(rect.size.x, rect.size.y) * 0.5)
		var below: bool = tip != null and tip.y > rect.end.y
		var above: bool = tip != null and tip.y < rect.position.y
		var out := PackedVector2Array()
		var centers := [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r),
			rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
		for c in 4:
			for i in STEPS + 1:
				var a := PI + c * PI * 0.5 + i * PI * 0.5 / STEPS
				var u := Vector2(cos(a), sin(a))
				_add(out, centers[c] + Vector2(signf(u.x) * pow(absf(u.x), 2.0 / EXPONENT),
					signf(u.y) * pow(absf(u.y), 2.0 / EXPONENT)) * r)
			if (c == 0 and above) or (c == 2 and below):
				_tail(out, rect, r, tip, tail_half, 1.0 if c == 0 else -1.0)
		return out

	## dir: +1 walking the top edge rightwards, -1 the bottom edge leftwards.
	func _tail(out: PackedVector2Array, rect: Rect2, r: float, tip: Vector2, half: float, dir: float) -> void:
		var reach := r + half + join_round
		var x := clampf(tip.x, rect.position.x + reach, maxf(rect.end.x - reach, rect.position.x + reach))
		var y := rect.position.y if dir > 0.0 else rect.end.y
		var first := Vector2(x - half * dir, y)
		var last := Vector2(x + half * dir, y)
		var side_in := (tip - first).normalized()
		var side_out := (last - tip).normalized()
		_curve(out, first - Vector2(join_round * dir, 0), first, first + side_in * join_round)
		_curve(out, tip - side_in * TIP_ROUND, tip, tip + side_out * TIP_ROUND)
		_curve(out, last - side_out * join_round, last, last + Vector2(join_round * dir, 0))

	func _curve(out: PackedVector2Array, from: Vector2, control: Vector2, to: Vector2) -> void:
		for i in 7:
			var t := i / 6.0
			_add(out, from.lerp(control, t).lerp(control.lerp(to, t), t))

	func _add(out: PackedVector2Array, p: Vector2) -> void:
		if out.is_empty() or out[-1].distance_squared_to(p) > 0.04:
			out.append(p)

	## Solid polygon plus a ring that fades to transparent (the anti-aliasing).
	func _fill(item: RID, points: PackedVector2Array, rect: Rect2, a: Color, b: Color) -> void:
		var n := points.size()
		if points[0].distance_squared_to(points[n - 1]) <= 0.04:
			n -= 1
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		for i in n:
			var before := (points[i] - points[(i - 1 + n) % n]).normalized()
			var after := (points[(i + 1) % n] - points[i]).normalized()
			var dir := before + after
			var normal := Vector2(dir.y, -dir.x).normalized()
			inner.append(points[i] - normal * AA * 0.5)
			outer.append(points[i] + normal * AA * 0.5)
		var indices := Geometry2D.triangulate_polygon(inner)
		if indices.is_empty():
			return
		var vertices := inner + outer
		var colors := PackedColorArray()
		for i in vertices.size():
			var color := a.lerp(b, clampf((vertices[i].y - rect.position.y) / rect.size.y, 0.0, 1.0))
			if i >= n:
				color.a = 0.0
			colors.append(color)
		for i in n:
			var j := (i + 1) % n
			indices.append_array(PackedInt32Array([i, n + i, n + j, i, n + j, j]))
		RenderingServer.canvas_item_add_triangle_array(item, indices, vertices, colors)
