@tool
class_name UISkin
extends RefCounted
## The UI skin: ONE hand-drawn sheet (assets/sprites/ui/ui_skin_atlas.png, from Aseprite) with every
## piece of every component, and the "gabarito" below. All in ART pixels (1x); the game shows
## them at SCALE (1 since the 640x360 base: 1 art pixel = 1 base pixel). Repaint the PNG = the
## whole UI changes.
## Guide image: assets/sprites/Aseprite/Templates/Guia UI skin.png (docs/design-system.md).
##
## Every piece sits in a CELL with transparent padding around it (3+ px each side; catalog
## layout by Vivi, art at 3,3 of each cell), so it can be redrawn "bulkier" later without a new
## gabarito (source: assets/sprites/Aseprite/UI Skin.aseprite). The code always reads the
## whole cell, lines the ART box up with the control, and lets whatever is drawn in the padding
## spill outside the control (layout stays the same).
##
## A piece = [cell Rect2i (in the sheet), art Rect2i (inside the cell), nine-slice margins of the
## art Vector4i(left, top, right, bottom)]. Margins 0 = drawn as is (no stretching).

const SHEET := "res://assets/sprites/ui/ui_skin_atlas.png"
const SHEET_SIZE := Vector2i(414, 898)
const SCALE := 1

## States of a button, in sheet order.
const BUTTON_STATES := ["normal", "hover", "pressed", "disabled"]

## Catalog layout v2 (Vivi): one box per component with its name strip, states side by side
## under it; each state in its own cell with 3 px of padding. The nine-slice margins say what
## stretches, so a 48x16 drawing still fits a button of any size.
const PIECES := {
	"button_normal": [Rect2i(7, 15, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 2, 2, 3)],
	"button_hover": [Rect2i(64, 15, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 2, 2, 3)],
	"button_pressed": [Rect2i(121, 15, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 2, 2, 3)],
	"button_disabled": [Rect2i(178, 15, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 2, 2, 3)],
	"primary_normal": [Rect2i(7, 61, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 2, 2, 3)],
	"primary_hover": [Rect2i(64, 61, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 2, 2, 3)],
	"primary_pressed": [Rect2i(121, 61, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 2, 2, 3)],
	"primary_disabled": [Rect2i(178, 61, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 2, 2, 3)],
	"toggle_off": [Rect2i(7, 107, 18, 13), Rect2i(3, 3, 12, 7), Vector4i(0, 0, 0, 0)],
	"toggle_on": [Rect2i(28, 107, 18, 13), Rect2i(3, 3, 12, 7), Vector4i(0, 0, 0, 0)],
	"toggle_disabled": [Rect2i(60, 107, 18, 13), Rect2i(3, 3, 12, 7), Vector4i(0, 0, 0, 0)],
	"knob_normal": [Rect2i(111, 107, 11, 11), Rect2i(3, 3, 5, 5), Vector4i(0, 0, 0, 0)],
	"knob_hover": [Rect2i(144, 107, 11, 11), Rect2i(3, 3, 5, 5), Vector4i(0, 0, 0, 0)],
	"knob_disabled": [Rect2i(182, 107, 11, 11), Rect2i(3, 3, 5, 5), Vector4i(0, 0, 0, 0)],
	"slider_track": [Rect2i(7, 144, 70, 10), Rect2i(3, 3, 64, 4), Vector4i(2, 1, 2, 1)],
	"slider_fill": [Rect2i(80, 144, 70, 10), Rect2i(3, 3, 64, 4), Vector4i(2, 1, 2, 1)],
	"grabber_normal": [Rect2i(19, 178, 9, 12), Rect2i(3, 3, 3, 6), Vector4i(0, 0, 0, 0)],
	"grabber_hover": [Rect2i(52, 178, 9, 12), Rect2i(3, 3, 3, 6), Vector4i(0, 0, 0, 0)],
	"grabber_disabled": [Rect2i(90, 178, 9, 12), Rect2i(3, 3, 3, 6), Vector4i(0, 0, 0, 0)],
	"popup": [Rect2i(7, 214, 54, 38), Rect2i(3, 3, 48, 32), Vector4i(2, 2, 2, 2)],
	"popup_hover": [Rect2i(64, 214, 50, 15), Rect2i(3, 3, 44, 9), Vector4i(1, 1, 1, 1)],
	"arrow_down": [Rect2i(122, 214, 11, 9), Rect2i(3, 3, 5, 3), Vector4i(0, 0, 0, 0)],
	"check": [Rect2i(150, 214, 9, 9), Rect2i(3, 3, 3, 3), Vector4i(0, 0, 0, 0)],
	"tab": [Rect2i(7, 276, 46, 14), Rect2i(3, 3, 40, 8), Vector4i(2, 2, 2, 0)],
	"panel": [Rect2i(56, 276, 70, 38), Rect2i(3, 3, 64, 32), Vector4i(2, 2, 2, 2)],
	"divider": [Rect2i(134, 276, 7, 22), Rect2i(3, 3, 1, 16), Vector4i(0, 2, 0, 2)],
	"panel_light": [Rect2i(158, 276, 54, 38), Rect2i(3, 3, 48, 32), Vector4i(2, 2, 2, 4)],
	"header": [Rect2i(7, 338, 70, 18), Rect2i(3, 3, 64, 12), Vector4i(2, 2, 2, 3)],
	"banner": [Rect2i(87, 338, 86, 20), Rect2i(3, 3, 80, 14), Vector4i(5, 2, 5, 3)],
	"snackbar_info": [Rect2i(7, 382, 78, 20), Rect2i(3, 3, 72, 14), Vector4i(5, 2, 2, 3)],
	"snackbar_ok": [Rect2i(88, 382, 78, 20), Rect2i(3, 3, 72, 14), Vector4i(5, 2, 2, 3)],
	"snackbar_error": [Rect2i(169, 382, 78, 20), Rect2i(3, 3, 72, 14), Vector4i(5, 2, 2, 3)],
	"field_normal": [Rect2i(7, 426, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 3, 2, 2)],
	"field_focus": [Rect2i(64, 426, 54, 22), Rect2i(3, 3, 48, 16), Vector4i(2, 3, 2, 2)],
	"checkbox_off": [Rect2i(129, 426, 15, 15), Rect2i(3, 3, 9, 9), Vector4i(0, 0, 0, 0)],
	"checkbox_on": [Rect2i(148, 426, 15, 15), Rect2i(3, 3, 9, 9), Vector4i(0, 0, 0, 0)],
	"checkbox_disabled": [Rect2i(179, 426, 15, 15), Rect2i(3, 3, 9, 9), Vector4i(0, 0, 0, 0)],
	"radio_off": [Rect2i(8, 472, 15, 15), Rect2i(3, 3, 9, 9), Vector4i(0, 0, 0, 0)],
	"radio_on": [Rect2i(27, 472, 15, 15), Rect2i(3, 3, 9, 9), Vector4i(0, 0, 0, 0)],
	"badge": [Rect2i(60, 472, 17, 15), Rect2i(3, 3, 11, 9), Vector4i(3, 2, 3, 2)],
	"scroll_track": [Rect2i(104, 472, 11, 26), Rect2i(3, 3, 5, 20), Vector4i(0, 2, 0, 2)],
	"scroll_grab": [Rect2i(133, 472, 11, 16), Rect2i(3, 3, 5, 10), Vector4i(0, 2, 0, 3)],
	# Horizontal bar: the SAME cells, the ends kept on the left / right too (with left / right 0 the
	# rounded end columns stretched along the bar and it thinned at the ends). The track is symmetric,
	# so this equals the vertical one turned 90°; the grab keeps its light on top (never turned: it
	# has drawn light and shadow). A hand-drawn horizontal grab may replace it later.
	"scroll_track_h": [Rect2i(104, 472, 11, 26), Rect2i(3, 3, 5, 20), Vector4i(2, 2, 2, 2)],
	"scroll_grab_h": [Rect2i(133, 472, 11, 16), Rect2i(3, 3, 5, 10), Vector4i(2, 2, 2, 2)],
	# Focus cursor (keyboard / gamepad) and bar (life, energy, progress): Vivi 2026-11-11.
	"focus": [Rect2i(12, 522, 22, 22), Rect2i(3, 3, 16, 16), Vector4i(3, 3, 3, 3)],
	"focus_pressed": [Rect2i(52, 522, 22, 22), Rect2i(3, 3, 16, 16), Vector4i(3, 3, 3, 3)],
	# Adjusting (slider / stepper): the focus frame with ◀ ▶ in the middle of the sides. The cursor
	# draws "focus" and then only the arrows (they never stretch with a tall control).
	"focus_edit": [Rect2i(150, 522, 22, 22), Rect2i(3, 3, 16, 16), Vector4i(3, 3, 3, 3)],
	"bar_track": [Rect2i(8, 569, 54, 14), Rect2i(3, 3, 48, 8), Vector4i(2, 2, 2, 2)],
	"bar_track_disabled": [Rect2i(66, 569, 54, 14), Rect2i(3, 3, 48, 8), Vector4i(2, 2, 2, 2)],
	"bar_fill": [Rect2i(124, 571, 22, 10), Rect2i(3, 3, 16, 4), Vector4i(1, 1, 1, 1)],
	"bar_fill_low": [Rect2i(156, 571, 22, 10), Rect2i(3, 3, 16, 4), Vector4i(1, 1, 1, 1)],
	"bar_fill_trail": [Rect2i(188, 571, 22, 10), Rect2i(3, 3, 16, 4), Vector4i(1, 1, 1, 1)],
	# Button prompt (Vivi, sections TECLA and PAD): the key stretches in width; the pad is fixed.
	"key_normal": [Rect2i(184, 522, 20, 22), Rect2i(3, 3, 14, 16), Vector4i(2, 2, 2, 4)],
	"key_pressed": [Rect2i(207, 522, 20, 22), Rect2i(3, 3, 14, 16), Vector4i(2, 3, 2, 3)],
	"key_disabled": [Rect2i(230, 522, 20, 22), Rect2i(3, 3, 14, 16), Vector4i(2, 2, 2, 4)],
	"pad_normal": [Rect2i(123, 176, 20, 21), Rect2i(3, 3, 14, 15), Vector4i(2, 2, 2, 2)],
	"pad_pressed": [Rect2i(146, 176, 20, 21), Rect2i(3, 3, 14, 15), Vector4i(2, 2, 2, 2)],
	"pad_disabled": [Rect2i(169, 176, 20, 21), Rect2i(3, 3, 14, 15), Vector4i(2, 2, 2, 2)],
	# In-world UI (Vivi, section IN-WORLD UI, v3 "switch style"): the vertical mash bar (the human's
	# angled drawing, fixed size: the fill is the WHOLE bar, cropped from the bottom, never
	# nine-sliced; its cell lines up with the track's cell), the balloon around the button
	# (nine-slice) with its tail, the 3 sparks above it (ONE piece the human arranges), the alert
	# "!" balloon and the 6 frames of the jukebox on/off switch (same cell size, drawing in the
	# same place: toggle_off = 0, 1, 2, 3; toggle_on = 3, 4, 5, 0).
	"bar_v_track": [Rect2i(16, 623, 30, 52), Rect2i(7, 5, 18, 44), Vector4i(0, 0, 0, 0)],
	"bar_v_track_disabled": [Rect2i(63, 623, 30, 52), Rect2i(7, 5, 18, 44), Vector4i(0, 0, 0, 0)],
	"bar_v_fill": [Rect2i(110, 623, 30, 52), Rect2i(12, 10, 8, 31), Vector4i(0, 0, 0, 0)],
	"bar_v_fill_low": [Rect2i(157, 623, 30, 52), Rect2i(12, 10, 8, 31), Vector4i(0, 0, 0, 0)],
	"bar_v_fill_trail": [Rect2i(204, 623, 30, 52), Rect2i(12, 10, 8, 31), Vector4i(0, 0, 0, 0)],
	"mash_balloon": [Rect2i(24, 688, 22, 24), Rect2i(3, 3, 16, 18), Vector4i(3, 3, 3, 5)],
	"mash_balloon_tail": [Rect2i(82, 688, 10, 10), Rect2i(3, 3, 4, 4), Vector4i(0, 0, 0, 0)],
	"mash_sparks": [Rect2i(128, 688, 40, 24), Rect2i(3, 7, 34, 10), Vector4i(0, 0, 0, 0)],
	"alert_balloon": [Rect2i(205, 688, 15, 18), Rect2i(3, 3, 9, 12), Vector4i(0, 0, 0, 0)],
	"jukebox_toggle_0": [Rect2i(9, 724, 36, 27), Rect2i(5, 4, 26, 19), Vector4i(0, 0, 0, 0)],
	"jukebox_toggle_1": [Rect2i(48, 724, 36, 27), Rect2i(5, 5, 26, 18), Vector4i(0, 0, 0, 0)],
	"jukebox_toggle_2": [Rect2i(87, 724, 36, 27), Rect2i(3, 3, 28, 21), Vector4i(0, 0, 0, 0)],
	"jukebox_toggle_3": [Rect2i(126, 724, 36, 27), Rect2i(5, 4, 26, 19), Vector4i(0, 0, 0, 0)],
	"jukebox_toggle_4": [Rect2i(165, 724, 36, 27), Rect2i(5, 5, 26, 18), Vector4i(0, 0, 0, 0)],
	"jukebox_toggle_5": [Rect2i(204, 724, 36, 27), Rect2i(5, 3, 28, 21), Vector4i(0, 0, 0, 0)],
	# Price tag in the world (Vivi, section IN-WORLD UI, row "Etiqueta preco"): a plate with a window
	# that stretches around the price + coin (nine-slice), and a tail pointing down like the mash
	# balloon's. buy = can pay (yellow), broke = not enough coins (red), out = not for sale now
	# (grey, with its grey tail).
	"price_tag_buy": [Rect2i(14, 765, 18, 26), Rect2i(3, 3, 12, 20), Vector4i(3, 3, 3, 6)],
	"price_tag_broke": [Rect2i(52, 765, 18, 26), Rect2i(3, 3, 12, 20), Vector4i(3, 3, 3, 6)],
	"price_tag_out": [Rect2i(90, 765, 18, 26), Rect2i(3, 3, 12, 20), Vector4i(3, 3, 3, 6)],
	"price_tag_tail": [Rect2i(130, 772, 10, 10), Rect2i(3, 3, 4, 4), Vector4i(0, 0, 0, 0)],
	"price_tag_tail_out": [Rect2i(168, 772, 10, 10), Rect2i(3, 3, 4, 4), Vector4i(0, 0, 0, 0)],
	# Bag and book (Vivi, section BAG AND BOOK; PLACEHOLDERS for the artist to paint over): the
	# item slot well, the polaroid paper and the journal page (single sheet, or left / right page
	# of the open book, spine on the inner side). All nine-slice.
	"slot": [Rect2i(10, 818, 30, 30), Rect2i(3, 3, 24, 24), Vector4i(4, 4, 4, 4)],
	"slot_disabled": [Rect2i(48, 818, 30, 30), Rect2i(3, 3, 24, 24), Vector4i(4, 4, 4, 4)],
	"polaroid": [Rect2i(88, 818, 30, 34), Rect2i(3, 3, 24, 28), Vector4i(3, 3, 3, 4)],
	"paper": [Rect2i(126, 818, 34, 34), Rect2i(3, 3, 28, 28), Vector4i(4, 4, 4, 4)],
	"paper_left": [Rect2i(164, 818, 34, 34), Rect2i(3, 3, 28, 28), Vector4i(4, 4, 4, 4)],
	"paper_right": [Rect2i(202, 818, 34, 34), Rect2i(3, 3, 28, 28), Vector4i(4, 4, 4, 4)],
}



## Knob position on the toggle track ART (art px): OFF x, ON x, y.
const KNOB_OFF_X := 1
const KNOB_ON_X := 6
const KNOB_Y := 1

static var _sheet: Texture2D
## A skin's draw delegate (docs/arquitetura.md, rule 79): null = the atlas (pixel, today's code).
## Set ONCE at boot by a skin's activation (scripts/ui/skins/); then every draw below and both skin
## StyleBoxes call flat.draw_piece(ci, piece, rect, color) instead. Geometry (size_of, margins,
## cell, art) still reads the atlas, so the layout does not change, except the few small controls
## a skin enlarges (skin_size: toggle, knobs, − + buttons).
static var flat: Object = null
## Goes up every time the sheet is reimported (repainted): caches built from it check this.
static var version := 0
static var _image: Image
static var _roles := {}  # piece -> {rgb html: role}
static var _recolored := {}  # key -> ImageTexture
## Most recolored pieces kept (dragging a color picker makes one per color): the oldest goes first.
const RECOLOR_CAP := 64


static func sheet() -> Texture2D:
	if _sheet == null and ResourceLoader.exists(SHEET):
		_sheet = load(SHEET)
		_check_size()
		_sheet.changed.connect(_check_size)
		_sheet.changed.connect(_on_sheet_changed)
	return _sheet


static func _on_sheet_changed() -> void:
	version += 1
	_image = null
	_roles.clear()
	_recolored.clear()


# --- Recolor (variants: the skin's drawing in other colors) --------------------------------

## Color roles of a piece, found from the DRAWING itself (no key colors needed):
##   "border" = the outline (color of the art's top edge, middle),
##   "bg"     = the most used color inside,
##   "light"  = colors above the bg in the middle column (the light line on top),
##   "shadow" = colors below it (the lip / shadow at the bottom).
## Any other color (a stripe, an icon) keeps its own color. Returns {rgb html: role}.
static func roles(piece: String) -> Dictionary:
	if _roles.has(piece):
		return _roles[piece]
	var map := {}
	var img := _sheet_image()
	if img == null:
		return map
	var a := art(piece)
	# A vertical bar fill is shaded across (left = light, right = shadow): read it along the
	# middle ROW instead of the middle column.
	var across := piece.begins_with("bar_v_fill")
	var border := img.get_pixelv(Vector2i(a.position.x, a.position.y + a.size.y / 2) if across else Vector2i(a.position.x + a.size.x / 2, a.position.y))
	var bkey := border.to_html(false)
	map[bkey] = "border"
	var counts := {}
	for y in a.size.y:
		for x in a.size.x:
			var c := img.get_pixel(a.position.x + x, a.position.y + y)
			if c.a > 0.0 and c.to_html(false) != bkey:
				counts[c.to_html(false)] = counts.get(c.to_html(false), 0) + 1
	var bg := ""
	for k: String in counts:
		if bg.is_empty() or counts[k] > counts[bg]:
			bg = k
	if bg.is_empty():
		_roles[piece] = map
		return map
	map[bg] = "bg"
	var seen_bg := false
	for i in (a.size.x if across else a.size.y):
		var c := img.get_pixel(a.position.x + i, a.position.y + a.size.y / 2) if across else img.get_pixel(a.position.x + a.size.x / 2, a.position.y + i)
		var k := c.to_html(false)
		if c.a == 0.0 or k == bkey:
			continue
		if k == bg:
			seen_bg = true
		elif not map.has(k):
			map[k] = "shadow" if seen_bg else "light"
	_roles[piece] = map
	return map


## The piece's whole CELL as a texture with its roles repainted: colors = {role: Color}
## (missing role = keeps the drawn color). Cached until the sheet changes.
static func recolored(piece: String, colors: Dictionary) -> Texture2D:
	var key := piece
	for r in ["border", "bg", "light", "shadow"]:
		key += ":" + (colors[r].to_html() if colors.has(r) else "-")
	if _recolored.has(key):
		return _recolored[key]
	var img := _sheet_image()
	if img == null:
		return null
	var cell_img := img.get_region(cell(piece))
	var map := roles(piece)
	for y in cell_img.get_height():
		for x in cell_img.get_width():
			var c := cell_img.get_pixel(x, y)
			if c.a == 0.0:
				continue
			var role: String = map.get(c.to_html(false), "")
			if colors.has(role):
				var to: Color = colors[role]
				cell_img.set_pixel(x, y, Color(to, c.a * to.a))
	var tex := ImageTexture.create_from_image(cell_img)
	if _recolored.size() >= RECOLOR_CAP:
		_recolored.erase(_recolored.keys()[0])
	_recolored[key] = tex
	return tex


static func _sheet_image() -> Image:
	if _image == null and sheet():
		_image = sheet().get_image()
		if _image and _image.is_compressed():
			_image.decompress()
	return _image


## A sheet of another size = the PNG and this gabarito don't match (old export, or an old copy
## of this script still loaded in the editor: Project > Reload Current Project).
static func _check_size() -> void:
	if _sheet and Vector2i(_sheet.get_size()) != SHEET_SIZE:
		push_warning("UISkin: %s is %s but the gabarito expects %s: pieces will look wrong."
				% [SHEET, Vector2i(_sheet.get_size()), SHEET_SIZE])


## Editor: redraw `item` when the sheet is reimported (repainted in Aseprite), so the editor
## shows the new look right away, like the game does. Call it from a component's _ready().
static func watch(item: CanvasItem) -> void:
	var tex := sheet()
	if tex and Engine.is_editor_hint() and not tex.changed.is_connected(item.queue_redraw):
		tex.changed.connect(item.queue_redraw)


## Same for a StyleBox (UIVariantStyleBox): it re-emits `changed`, so every control using it
## redraws with the new drawing.
static func watch_style(box: StyleBox) -> void:
	var tex := sheet()
	if tex and not tex.changed.is_connected(box.emit_changed):
		tex.changed.connect(box.emit_changed)


## The piece's whole cell in the sheet (art + padding).
## The PAINTED pixels of a piece's cell on the sheet (its used rect, sheet px): for pieces drawn
## by what was painted, whatever its size (the mash sparks). Empty cell = a zero-size rect.
static func painted(piece: String) -> Rect2i:
	var c := cell(piece)
	var img := _sheet_image()
	if img == null:
		return Rect2i(c.position, Vector2i.ZERO)
	var used := img.get_region(c).get_used_rect()
	return Rect2i(c.position + used.position, used.size)


static func cell(piece: String) -> Rect2i:
	return PIECES[piece][0]


## The art box in the sheet (absolute).
static func art(piece: String) -> Rect2i:
	var a: Rect2i = PIECES[piece][1]
	return Rect2i(cell(piece).position + a.position, a.size)


## Nine-slice margins of the art box.
static func margins(piece: String) -> Vector4i:
	return PIECES[piece][2]


## Transparent padding around the art: Vector4i(left, top, right, bottom).
static func padding(piece: String) -> Vector4i:
	var c := cell(piece)
	var a := art(piece)
	return Vector4i(a.position.x - c.position.x, a.position.y - c.position.y,
			c.end.x - a.end.x, c.end.y - a.end.y)


## Screen size of a piece's ART box (what the layout uses). A skin may enlarge a few small
## controls (toggle, knobs: flat.size_override); pixel = always the atlas.
static func size_of(piece: String) -> Vector2:
	var skin := skin_size(piece)
	return skin if skin != Vector2.ZERO else Vector2(art(piece).size * SCALE)


## The active skin's size for a piece or a named control ("step_button"); Vector2.ZERO = none
## (pixel, or the skin keeps the pixel size).
static func skin_size(piece: String) -> Vector2:
	if flat and flat.has_method(&"size_override"):
		return flat.size_override(piece)
	return Vector2.ZERO


## Draws a piece as is (no stretching): its ART top-left at `pos` (the padding spills out).
static func draw_piece(item: CanvasItem, piece: String, pos: Vector2, modulate := Color.WHITE) -> void:
	if flat:
		flat.draw_piece(item.get_canvas_item(), piece, Rect2(pos, size_of(piece)), modulate)
		return
	var tex := sheet()
	if tex == null:
		return
	var c := cell(piece)
	var p := padding(piece)
	var dest := Rect2(pos - Vector2(p.x, p.y) * SCALE, Vector2(c.size * SCALE))
	item.draw_texture_rect_region(tex, dest, Rect2(c), modulate)


## Draws only the bottom `rows` art rows of a piece, unstretched, with its ART box top-left at
## `pos` (the rows land where they sit in the full drawing): a bar filled from the bottom by
## CROP. `cell_texture`: as in nine_patch (e.g. UISkin.recolored()).
static func draw_bottom_rows(ci: RID, piece: String, pos: Vector2, rows: int,
		modulate := Color.WHITE, cell_texture: Texture2D = null) -> void:
	if flat:
		var fa := art(piece)
		var fr := mini(rows, fa.size.y)
		if fr > 0:
			flat.draw_piece(ci, piece, Rect2(pos + Vector2(0, fa.size.y - fr) * SCALE,
					Vector2(fa.size.x, fr) * SCALE), modulate)
		return
	var tex := cell_texture if cell_texture else sheet()
	var a := art(piece)
	rows = mini(rows, a.size.y)
	if tex == null or rows <= 0:
		return
	var src := Rect2i(a.position.x, a.end.y - rows, a.size.x, rows)
	if cell_texture:
		src.position -= cell(piece).position
	var dest := Rect2(pos + Vector2(0, a.size.y - rows) * SCALE, Vector2(src.size * SCALE))
	RenderingServer.canvas_item_add_texture_rect_region(ci, dest, tex.get_rid(), Rect2(src), modulate)


## Draws a piece nine-sliced so its ART box fills `rect` (screen px).
static func draw_nine(item: CanvasItem, piece: String, rect: Rect2, modulate := Color.WHITE) -> void:
	if flat:
		flat.draw_piece(item.get_canvas_item(), piece, rect, modulate)
		return
	nine_patch(item.get_canvas_item(), piece, rect, SCALE, modulate)


## Nine-slice of a piece with RenderingServer (also used by UISkinStyleBox): the ART box lines up
## with `rect`; the cell padding is drawn around it (corners never stretch, padding included).
## `cell_texture`: draw from this texture instead of the sheet; it holds just the piece's cell
## (e.g. UISkin.recolored()).
static func nine_patch(ci: RID, piece: String, rect: Rect2, scale: int,
		modulate := Color.WHITE, cell_texture: Texture2D = null) -> void:
	if flat:
		flat.draw_piece(ci, piece, rect, modulate)
		return
	var tex := cell_texture if cell_texture else sheet()
	if tex == null or rect.size.x <= 0 or rect.size.y <= 0:
		return
	var src := cell(piece)
	if cell_texture:
		src = Rect2i(Vector2i.ZERO, src.size)
	var p := padding(piece)
	var am := margins(piece)
	# Corners = art margin + padding (both keep their size).
	var m := Vector4i(p.x + am.x, p.y + am.y, p.z + am.z, p.w + am.w)
	var dest := Rect2(rect.position - Vector2(p.x, p.y) * scale,
			rect.size + Vector2(p.x + p.z, p.y + p.w) * scale)
	var rid := tex.get_rid()
	var sx := [src.position.x, src.position.x + m.x, src.end.x - m.z, src.end.x]
	var sy := [src.position.y, src.position.y + m.y, src.end.y - m.w, src.end.y]
	var dx := [dest.position.x, dest.position.x + m.x * scale, dest.end.x - m.z * scale, dest.end.x]
	var dy := [dest.position.y, dest.position.y + m.y * scale, dest.end.y - m.w * scale, dest.end.y]
	for j in 3:
		for i in 3:
			var s := Rect2(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j])
			var d := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if s.size.x <= 0 or s.size.y <= 0 or d.size.x <= 0 or d.size.y <= 0:
				continue
			RenderingServer.canvas_item_add_texture_rect_region(ci, d, rid, s, modulate)
