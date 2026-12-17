class_name UISkinFlat
extends RefCounted
## The draw delegate of a flat skin (docs/arquitetura.md, rule 79): set as UISkin.flat by
## UISkinTokens.activate(), it draws every skin piece (UISkin.draw_* and both skin StyleBoxes) as a
## StyleBoxFlat built from the tokens, in the same rect the atlas piece would fill. Each piece
## belongs to a FAMILY (by its name's prefix); a piece of no family (game pieces: price tags,
## jukebox...) is a generic rounded rect.
## The layout, in kit px, reads the atlas, except the few small controls the tokens enlarge
## (size_override: toggle, knobs, − + buttons).
## `color`: the piece's color from the caller (a theme box's bound color, a tint); white or
## transparent = the family's own color.
## Shape tokens: radius (cards), radius_chip, radius_small; border_width (fields, checkboxes,
## radios) vs border_width_raised (buttons, panels, popups, keys, knobs: 0 = shadow only).

## Families the kit uses (prefix -> family). Longest prefix first wins.
const FAMILIES := {
	"button_": &"button", "primary_": &"primary", "field_focus": &"field_focus", "field_": &"field",
	"focus_edit": &"focus", "focus": &"focus", "panel_light": &"panel_light", "panel": &"panel",
	"popup_hover": &"popup_hover", "popup": &"popup", "header": &"header", "tab": &"tab",
	"toggle_": &"toggle", "knob_": &"knob", "grabber_": &"knob", "slider_track": &"track",
	"slider_fill": &"fill", "scroll_track": &"scroll_track", "scroll_grab": &"scroll_grab",
	"checkbox_": &"checkbox", "check": &"check", "radio_": &"radio", "divider": &"divider",
	"badge": &"badge", "snackbar_": &"snackbar", "key_": &"key", "pad_": &"key", "banner": &"banner",
	"arrow_down": &"arrow",
}
## Families drawn with a solid shadow under them.
## Secondary buttons are flat filled chips; the primary keeps a ledge in its own darker coral.
const RAISED := [&"primary", &"panel", &"popup", &"knob", &"snackbar", &"banner", &"key"]
## Anti-aliasing of the rounded edges (kit px; ~1 screen px at x3).
const AA := 0.4

## Vector icons of the skin (Phosphor Icons, MIT, assets/skins/<skin>/icons/LICENSE-phosphor.txt:
## "Fill" weight, and "Bold" for the line glyphs x / − / + / check / carets so they stay open
## strokes; white SVGs the caller paints): UIIcon.Icon names (UIIcon.draw_icon) and the kit's own
## names (icon_texture), including tools the kit will need (anchor, crosshair, bounds...).
const ICON_FILES := {
	&"CLOSE": "x", &"BUG": "bug", &"PLAY": "play", &"STOP": "stop", &"PAUSE": "pause",
	&"EYE": "eye", &"LOCK": "lock", &"UNLOCK": "lock-open", &"CHECK": "check",
	&"ZOOM_IN": "plus", &"ZOOM_OUT": "minus", &"REFRESH": "arrow-clockwise", &"SETTINGS": "gear",
	&"SAVE": "floppy-disk", &"GRID": "grid-four", &"CAMERA": "camera", &"INFO": "info",
	&"MENU": "sliders-horizontal", &"CHEVRON_UP": "caret-up", &"CHEVRON_DOWN": "caret-down",
	&"CHEVRON_LEFT": "caret-left", &"CHEVRON_RIGHT": "caret-right",
	&"collapse": "minus", &"expand": "plus", &"pen": "paint-brush", &"eraser": "eraser",
	&"stamp": "number-circle-one", &"undo": "arrow-counter-clockwise", &"clear": "trash",
	&"full": "arrows-out", &"minimize": "arrows-in", &"step": "skip-forward", &"tag": "tag",
	&"idea": "lightbulb", &"person": "user", &"send": "paper-plane-right", &"folder": "folder-open",
	&"time": "clock", &"layout": "stack", &"move": "arrows-out-cardinal", &"search": "magnifying-glass",
	&"color": "palette", &"anchor": "anchor-simple", &"crosshair": "crosshair", &"bounds": "bounding-box",
	&"mesh": "cube", &"audio": "waveform", &"frame": "frame-corners", &"speed": "gauge",
}

var tokens: Resource
var _cache := {}
var _icons := {}  # "path|px" -> ImageTexture (null = no such file)


func _init(skin_tokens: Resource) -> void:
	tokens = skin_tokens


## A token by name (`fallback` when the tokens resource does not have it).
func tok(token: StringName, fallback: Variant) -> Variant:
	return tokens.get(token) if tokens and token in tokens else fallback


## The family of a piece (&"generic" when it has none).
static func family_of(piece: String) -> StringName:
	var best := ""
	for prefix: String in FAMILIES:
		if piece.begins_with(prefix) and prefix.length() > best.length():
			best = prefix
	return FAMILIES[best] if best != "" else &"generic"


## The skin's size for a piece or a named control (kit px); Vector2.ZERO = the pixel size.
## Pieces: toggle_* (toggle_size), knob_* / grabber_* (knob_size); names: &"step_button".
func size_override(piece: String) -> Vector2:
	var v := Vector2.ZERO
	if piece == "step_button":
		var s := int(tok(&"step_button", 0))
		v = Vector2(s, s)
	else:
		match family_of(piece):
			&"toggle":
				v = Vector2(tok(&"toggle_size", Vector2i.ZERO))
			&"knob":
				v = Vector2(tok(&"knob_size", Vector2i.ZERO))
	return v if v.x > 0 and v.y > 0 else Vector2.ZERO


## Draws `piece` filling `rect` (kit px) on the canvas item `ci`.
func draw_piece(ci: RID, piece: String, rect: Rect2, color := Color.WHITE) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var fam := family_of(piece)
	if fam == &"arrow":
		_draw_arrow(ci, rect, _given(color, UIPalette.TEXT))
		return
	if fam == &"check":
		_draw_check(ci, rect, _given(color, UIPalette.ON_ACCENT))
		return
	var sh := _shadow_for(piece, fam)
	if sh:
		sh.draw(ci, Rect2(rect.position + tokens.shadow_offset, rect.size))
	style_for(piece, color).draw(ci, rect)
	if (fam == &"checkbox" or fam == &"radio") and is_on(piece):
		var mark := Color(UIPalette.ON_ACCENT, _alpha(piece))
		var s := minf(rect.size.x, rect.size.y)
		var box := Rect2(rect.get_center() - Vector2(s, s) / 2.0, Vector2(s, s))
		if fam == &"checkbox":
			_draw_check(ci, box.grow(-s * 0.12), mark)
		else:
			RenderingServer.canvas_item_add_circle(ci, box.get_center(), s * 0.2, mark, true)


## The skin's vector icon `icon_name` (ICON_FILES) rasterized `px` screen pixels tall, white (the
## caller paints it). Null when the skin has no such icon (the caller draws the pixel one).
func icon_texture(icon_name: StringName, px: int) -> Texture2D:
	if not ICON_FILES.has(icon_name):
		return null
	return texture_file(icon_dir().path_join(String(ICON_FILES[icon_name]) + ".svg"), px)


## The skin's icon folder (assets/skins/<skin>/icons/, next to the tokens file).
func icon_dir() -> String:
	return tokens.resource_path.get_base_dir().path_join("icons") if tokens else ""


## The skin's input prompts folder (Kenney Input Prompts, CC0): kbm/, xbox/, ps/.
func prompt_dir() -> String:
	return tokens.resource_path.get_base_dir().path_join("prompts") if tokens else ""


## An imported picture (an SVG imported big) scaled down to `px` screen pixels tall, smoothly, once
## per size: drawn 1:1 on screen it stays sharp under the kit's NEAREST filter at any scale.
func texture_file(path: String, px: int) -> Texture2D:
	px = clampi(px, 4, 512)
	var key := "%s|%d" % [path, px]
	if _icons.has(key):
		return _icons[key]
	var src := load(path) as Texture2D if ResourceLoader.exists(path) else null
	var tex: Texture2D = null
	if src:
		var img := src.get_image()
		if img:
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			var w := maxi(1, roundi(px * float(img.get_width()) / img.get_height()))
			img.resize(w, px, Image.INTERPOLATE_LANCZOS)
			tex = ImageTexture.create_from_image(img)
	_icons[key] = tex
	return tex


## Whether a checkbox / radio piece is the marked one ("checkbox_on", "radio_on_disabled").
static func is_on(piece: String) -> bool:
	return piece.ends_with("_on") or piece.contains("_on_")


## The StyleBoxFlat a piece is drawn with (cached per piece and color).
func style_for(piece: String, color := Color.WHITE) -> StyleBoxFlat:
	var key := "%s|%s" % [piece, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var box := _build(piece, family_of(piece), color)
	_cache[key] = box
	return box


func _build(piece: String, fam: StringName, color: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.anti_aliasing_size = AA
	var r: int = tokens.radius
	var chip := int(tok(&"radius_chip", 6))
	var small := int(tok(&"radius_small", 4))
	var bw: int = tokens.border_width
	var raised := int(tok(&"border_width_raised", 0))
	var state := _state(piece)
	match fam:
		&"button":
			# A FILLED chip on the paper card (Tennis): light grey, flat, no shadow (a white raised button
			# on a white card read as a loose ledge). Hover / pressed = a step darker (below).
			b.bg_color = _given(color, UIPalette.SURFACE_RAISED)
			b.border_color = UIPalette.BORDER
			b.set_border_width_all(raised)
		&"primary":
			# The ONE main action (Submit): its own colour (primary_color), apart from the selection colour.
			b.bg_color = _given(color, tok(&"primary_color", UIPalette.ACCENT))
		&"field":
			b.bg_color = _given(color, UIPalette.SURFACE_RAISED)
			b.border_color = UIPalette.BORDER
			b.set_border_width_all(bw)
			r = small
		&"field_focus":
			b.bg_color = _given(color, UIPalette.SURFACE)
			b.border_color = tokens.focus_color
			b.set_border_width_all(tokens.focus_width)
			r = small
		&"focus":
			b.draw_center = false
			b.border_color = tokens.focus_color
			b.set_border_width_all(tokens.focus_width)
			b.set_expand_margin_all(1)
			r = int(tok(&"focus_radius", r))  # ONE shape for every control.
		&"panel", &"popup":
			b.bg_color = _given(color, UIPalette.SURFACE)
			b.border_color = UIPalette.BORDER
			b.set_border_width_all(raised)
		&"panel_light":
			b.bg_color = _given(color, UIPalette.SURFACE_RAISED)
		&"popup_hover":
			b.bg_color = _given(color, Color(UIPalette.ACCENT, 0.18))
			r = small
		&"header", &"tab":
			b.bg_color = _given(color, UIPalette.SURFACE_RAISED)
		&"toggle":
			b.bg_color = _given(color, tok(&"toggle_on_color", UIPalette.SUCCESS) if is_on(piece) else tok(&"toggle_off_color", UIPalette.BORDER))
			r = 99
		&"knob":
			b.bg_color = _given(color, Color.WHITE)
			b.border_color = UIPalette.ACCENT if state == &"hover" else UIPalette.BORDER
			b.set_border_width_all(maxi(raised, 1) if state == &"hover" else raised)
			r = 99
		&"track", &"scroll_track":
			b.bg_color = _given(color, UIPalette.SURFACE_LIGHT)
			r = 99
		&"fill":
			b.bg_color = _given(color, UIPalette.ACCENT)
			r = 99
		&"scroll_grab":
			b.bg_color = _given(color, UIPalette.TEXT_MUTED)
			r = 99
		&"checkbox", &"radio":
			var on := is_on(piece)
			b.bg_color = _given(color, UIPalette.ACCENT if on else UIPalette.SURFACE)
			b.border_color = UIPalette.ACCENT if on else UIPalette.BORDER
			b.set_border_width_all(bw + 1)
			r = 99 if fam == &"radio" else maxi(small - 1, 0)
		&"divider":
			b.bg_color = _given(color, UIPalette.BORDER)
			r = 0
		&"badge":
			b.bg_color = _given(color, UIPalette.ACCENT)
			r = 99
		&"snackbar":
			var by := {"info": UIPalette.INFO, "ok": UIPalette.SUCCESS, "error": UIPalette.DANGER}
			b.bg_color = _given(color, by.get(piece.trim_prefix("snackbar_"), UIPalette.INFO))
			r = chip
		&"key":
			b.bg_color = _given(color, UIPalette.SURFACE_RAISED)
			b.border_color = UIPalette.BORDER
			b.set_border_width_all(raised)
			r = chip
		&"banner":
			b.bg_color = _given(color, UIPalette.ACCENT)
		_:
			b.bg_color = _given(color, UIPalette.SURFACE_RAISED)
			r = chip
	match state:
		&"hover":
			if fam == &"button":
				b.bg_color = b.bg_color.darkened(0.06)  # Grey on white: hover goes a step darker.
			elif fam != &"knob":
				b.bg_color = b.bg_color.lightened(0.08)
		&"pressed":
			b.bg_color = b.bg_color.darkened(0.08)
	var k := _alpha(piece)
	b.bg_color.a *= k
	b.border_color.a *= k
	b.set_corner_radius_all(r)
	if fam == &"header" or fam == &"tab":
		b.corner_radius_bottom_left = 0
		b.corner_radius_bottom_right = 0
	return b


## How much opacity a piece keeps: disabled_alpha when disabled, else 1.
func _alpha(piece: String) -> float:
	var st := _state(piece)
	if st == &"disabled" or st == &"off_disabled":
		return float(tok(&"disabled_alpha", 0.45))
	return 1.0


## A solid shadow box under raised pieces (null = none).
func _shadow_for(piece: String, fam: StringName) -> StyleBoxFlat:
	if (tokens.shadow_offset as Vector2) == Vector2.ZERO or (tokens.shadow_color as Color).a <= 0.0:
		return null
	if not fam in RAISED:
		return null
	var st := _state(piece)
	if st == &"pressed" or st == &"disabled":
		return null
	var key := "shadow|" + piece
	if _cache.has(key):
		return _cache[key]
	var b := StyleBoxFlat.new()
	b.anti_aliasing_size = AA
	b.bg_color = tokens.shadow_color
	if fam == &"primary":  # The main button's ledge is a darker shade of it, not a grey smudge.
		b.bg_color = (tok(&"primary_color", UIPalette.ACCENT) as Color).darkened(0.28)
	var r := int(tokens.radius)
	if fam == &"knob":
		r = 99
	elif fam == &"snackbar" or fam == &"key":
		r = int(tok(&"radius_chip", 6))
	b.set_corner_radius_all(r)
	_cache[key] = b
	return b


## A rounded box in the skin's shape for code-drawn pieces (UIGroupPanel frame, invalid field, the
## anchor picker's cells): `radius` and `border` in kit px; `fill` transparent = outline only.
func box(fill: Color, border_color: Color, border: int, radius: int) -> StyleBoxFlat:
	var key := "box|%s|%s|%d|%d" % [fill.to_html(), border_color.to_html(), border, radius]
	if _cache.has(key):
		return _cache[key]
	var b := StyleBoxFlat.new()
	b.anti_aliasing_size = AA
	b.draw_center = fill.a > 0.0
	b.bg_color = fill
	b.border_color = border_color
	b.set_border_width_all(border)
	b.set_corner_radius_all(radius)
	_cache[key] = b
	return b


## The state part of a piece's name: normal, hover, pressed, disabled, on, off.
static func _state(piece: String) -> StringName:
	for s: String in ["hover", "pressed", "disabled", "on", "off", "focus"]:
		if piece.ends_with("_" + s):
			return StringName(s)
	return &"normal"


## The caller's color, unless it is white / transparent (= "as drawn": the family's own color).
static func _given(c: Color, fallback: Color) -> Color:
	if c.a <= 0.0 or c.is_equal_approx(Color.WHITE):
		return fallback
	return c


static func _draw_arrow(ci: RID, rect: Rect2, c: Color) -> void:
	var w := minf(rect.size.x, rect.size.y * 1.6)
	var h := w * 0.55
	var o := rect.get_center() - Vector2(w, h) / 2.0
	RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array([o, o + Vector2(w, 0), o + Vector2(w / 2.0, h)]),
			PackedColorArray([c]))


static func _draw_check(ci: RID, rect: Rect2, c: Color) -> void:
	var s := minf(rect.size.x, rect.size.y)
	var o := rect.get_center() - Vector2(s, s) / 2.0
	var pts := PackedVector2Array([o + Vector2(0.15, 0.55) * s, o + Vector2(0.4, 0.8) * s, o + Vector2(0.85, 0.25) * s])
	RenderingServer.canvas_item_add_polyline(ci, pts, PackedColorArray([c]), maxf(1.0, s * 0.18), true)
