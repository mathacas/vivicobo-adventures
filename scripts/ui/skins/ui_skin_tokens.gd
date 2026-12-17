@tool
class_name UISkinTokens
extends Resource
## A project-wide UI skin for the Debug Kit (docs/arquitetura.md, rule 79; planos/debug-kit-hd.md):
## the same DS components, another look. Edit it in the Inspector (assets/skins/<name>/ui_skin_<name>.tres,
## a seed: the project owns the values). The kit loads it by path from the Project Setting
## gpc_debug_kit/ui/skin and calls activate() by duck typing, ONCE at boot, before any UI exists.
## activate() writes the semantic colors and fonts (UIPalette.apply_skin), the draw delegate
## (UISkin.flat = UISkinFlat) and returns a theme derived from the pixel one. Never live.
## Sizes are kit px (the kit's frame scales them continuously).

## Font roles: the theme's font files (assets/ui/ui_font*.tres) and the UIPalette.FONTS names they replace.
const ROLE_FILES := {
	"ui_font.tres": &"title", "ui_font_label.tres": &"label", "ui_font_body.tres": &"body",
	"ui_font_body_bold.tres": &"body_bold", "ui_font_dialog.tres": &"dialog",
}
const ROLE_FONTS := {
	"Tiny5 Bold": &"title", "Tiny5": &"label", "Tiny5 Body": &"body", "Tiny5 Body Bold": &"body_bold",
	"Fusion Pixel 10": &"dialog", "Fusion Pixel 12": &"dialog",
}
## The theme metadata that lists the kit-only font copies (the frame rewrites their oversampling).
const META_FONTS := &"kit_skin_fonts"
const META_COLOR_TOKENS := &"color_tokens"

## Token name (UIPalette.ACCENT, SURFACE...) -> color. Names UIPalette does not know are reported.
@export var colors: Dictionary[StringName, Color] = {}

@export_group("Fonts")
## Titles and controls (buttons, switches, fields).
@export var font_title: Font
@export var size_title := 8
## 0 = as is; else the weight axis (a variable font like Rubik).
@export var weight_title := 0
## Labels next to controls, captions, tabs, tooltips (also the theme's default font).
@export var font_label: Font
@export var size_label := 8
@export var weight_label := 0
## Running text.
@export var font_body: Font
@export var size_body := 8
@export var weight_body := 0
@export var font_body_bold: Font
@export var size_body_bold := 8
@export var weight_body_bold := 0
## Dialogue lines.
@export var font_dialog: Font
@export var size_dialog := 8
@export var weight_dialog := 0

@export_group("Shape")
## Corner radius of cards: panels, windows, popups, header tops (kit px); buttons, toggles and
## tracks are pills (half their height).
@export var radius := 9
## Corner radius of chips: group frames, keys, snackbars, pieces of no family (kit px).
@export var radius_chip := 6
## Corner radius of small pieces: fields, the popup's hover row, checkboxes (one less), the anchor
## picker's cells (kit px).
@export var radius_small := 4
## Outline of fields, checkboxes and radios (kit px).
@export var border_width := 1
## Outline of buttons, panels, popups, keys and knobs (kit px): 0 = solid shadow only.
@export var border_width_raised := 0
## Solid shadow under raised pieces (kit px; zero = none).
@export var shadow_offset := Vector2(0, 2)
@export var shadow_color := Color(0.07, 0.1, 0.18, 0.28)
## The focus ring: one color, one width and ONE corner radius for every focused control (kit px),
## so the ring never changes shape while it moves between a pill, a field and a row.
@export var focus_color := Color.AQUA
@export var focus_width := 2
@export var focus_radius := 6
## The track of a toggle that is OFF (a grey that reads on white paper; BORDER did not).
@export var toggle_off_color := Color(0.788, 0.808, 0.859)
## Colour roles (rule 79): the SELECTION colour (ACCENT / SELECTED: picked chips, focus, sliders)
## is not the MAIN ACTION's. Toggle ON track (default = SUCCESS green).
@export var toggle_on_color := Color(0.498, 0.812, 0.29)
## The primary button (Submit, the one main action); bold text (its colour: theme_colors).
@export var primary_color := Color(0.898, 0.208, 0.169)
@export var primary_bold := true
## Filter of the kit's textures (icons stay pixel with NEAREST; fonts are oversampled anyway).
@export var texture_filter := CanvasItem.TEXTURE_FILTER_NEAREST
## Disabled pieces keep this much of their opacity (drawn by UISkinFlat); their text is
## TEXT_DISABLED (activate() binds every font_disabled_color to it).
@export_range(0.0, 1.0, 0.05) var disabled_alpha := 0.45

@export_group("Sizes")
## The small controls, bigger than the pixel ones (kit px; zero = the pixel size). The layout of
## every other piece still reads the atlas.
## Toggle track (pixel 12x7).
@export var toggle_size := Vector2i(16, 9)
## The knob of toggles and sliders (pixel 5x5 / 3x6).
@export var knob_size := Vector2i(7, 7)
## Side of each − + button of steppers and sliders (pixel 9).
@export var step_button := 12
## Extra room at both sides of a button's text (kit px), over the pixel theme's.
@export var button_pad_x := 2

@export_group("Theme overrides")
## Theme colors set AFTER the tokens, for one place only (a path like the color_tokens metadata:
## "UIWindowHeaderDebug/colors/font_color"). E.g. a light title on a colored header band.
@export var theme_colors: Dictionary[String, Color] = {}
## Theme constants by path ("UITitle/constants/shadow_offset_y").
@export var theme_constants: Dictionary[String, int] = {}

## The kit-only font copies made by activate() (their oversampling follows the kit's scale).
var kit_fonts: Array[FontFile] = []


## Activates the skin project-wide and returns the kit's theme (a deep copy of `base`). Null when the
## DS seed has no skin seam (an older ds_pixel): the caller warns and stays pixel.
func activate(base: Theme) -> Theme:
	var palette := load("res://scripts/ui/ui_palette.gd") as Script
	var skin := load("res://scripts/ui/ui_skin.gd") as Script
	if palette == null or skin == null or not palette.has_method(&"apply_skin") or not &"flat" in skin:
		return null
	var roles := {}  # role -> [FontVariation for the theme, FONTS row]
	for role: StringName in [&"title", &"label", &"body", &"body_bold", &"dialog"]:
		var f := get("font_" + role) as Font
		if f == null:
			continue
		roles[role] = _role_font(f, int(get("size_" + role)), int(get("weight_" + role)))
	var fonts := {}
	for font_name: String in ROLE_FONTS:
		if roles.has(ROLE_FONTS[font_name]):
			fonts[font_name] = roles[ROLE_FONTS[font_name]][1]
	var unknown: PackedStringArray = palette.call(&"apply_skin", colors, fonts)
	for n in unknown:
		push_warning("UISkinTokens: unknown color token %s (ignored)" % n)
	skin.set(&"flat", UISkinFlat.new(self))
	return _theme(base, roles, palette)


## The skin's font for a role: a kit-only copy of the file (never saved: its oversampling follows
## the kit's scale) + a FontVariation trimmed to its capitals like the pixel fonts (UIFonts).
## Returns [variation, FONTS row]; the row's metrics are measured from the font.
func _role_font(f: Font, size: int, weight: int) -> Array:
	var file := f as FontFile
	var base: Font = f
	if file:
		var copy := file.duplicate() as FontFile
		copy.hinting = TextServer.HINTING_NONE
		# Quarter-px glyph positions: whole kit px (= 3 screen px at 1080p) made the spacing uneven
		# ("snackBAr"); the kit draws scaled, so a quarter kit px is under one screen px.
		copy.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
		copy.oversampling = 1.0
		kit_fonts.append(copy)
		base = copy
	var m := measure(base, size)
	var v := FontVariation.new()
	v.base_font = base
	if weight > 0:
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	v.spacing_top = -int(m.cap_top)
	v.spacing_bottom = -(int(m.line) - int(m.cap_top) - int(m.cap_height))
	var row := [base, size, m.cap_top, m.cap_height, m.line, m.above, m.below, weight]
	return [v, row]


## The font's real metrics at `size` (kit px, whole): cap_top (line top to the top of "H"),
## cap_height, line height, above (ink of "Á" over the capitals), below (ink of "g" under them).
## Measured at 8x the size and brought down, so a fractional size still rounds right.
static func measure(f: Font, size: int) -> Dictionary:
	var k := 8
	var big := size * k
	var asc := f.get_ascent(big)
	var line := f.get_height(big)
	var cap := _ink(f, big, "H")
	var acc := _ink(f, big, "Á")
	var desc := _ink(f, big, "g")
	var cap_top := asc - cap.y
	return {
		cap_top = roundi(cap_top / k), cap_height = maxi(1, roundi(cap.y / k)), line = maxi(1, roundi(line / k)),
		above = maxi(0, roundi((acc.y - cap.y) / k)), below = maxi(0, roundi(desc.x / k)),
	}


## Ink of one glyph at `size`: (descent below the baseline, height above it), in px. Falls back to
## the font's metrics when the text server does not give the glyph box.
static func _ink(f: Font, size: int, ch: String) -> Vector2:
	var ts := TextServerManager.get_primary_interface()
	for rid: RID in f.get_rids():
		var gi := ts.font_get_glyph_index(rid, size, ch.unicode_at(0), 0)
		if gi == 0:
			continue
		var s := Vector2i(size, 0)
		ts.font_render_glyph(rid, s, gi)
		var off := ts.font_get_glyph_offset(rid, s, gi)
		var gs := ts.font_get_glyph_size(rid, s, gi)
		if gs.y > 0:
			return Vector2(maxf(0.0, gs.y + off.y), -off.y)
	return Vector2(f.get_descent(size), f.get_ascent(size) * 0.7)


## The kit's theme: `base` deep-copied, every color bound to a token (metadata color_tokens) rewritten
## with the token's value now, every font file swapped by role, default font = the label role.
func _theme(base: Theme, roles: Dictionary, palette: Script) -> Theme:
	var t := base.duplicate(true) as Theme
	var bound: Dictionary = base.get_meta(META_COLOR_TOKENS, {})
	for path: String in bound:
		var c: Variant = palette.call(&"token", String(bound[path]))
		if c is Color:
			write_color(t, path, c)
	for type in base.get_type_list():
		for n in base.get_icon_list(type):  # Pixel-art icons of the skin sheet -> drawn by the flat skin.
			var icon := base.get_icon(n, type)
			if icon and &"piece" in icon and icon.get_script() and String(icon.get_script().resource_path).ends_with("/ui_skin_texture.gd"):
				var p := String(icon.get(&"piece"))  # Its size from the atlas (the image may not be built yet).
				var s := Vector2(UISkin.art(p).size) * float(icon.get(&"pixel_scale")) if UISkin.PIECES.has(p) else icon.get_size()
				t.set_icon(n, type, UISkinFlatIcon.make(p, String(n), s))
		for n in base.get_font_list(type):
			var role: Variant = ROLE_FILES.get(base.get_font(n, type).resource_path.get_file())
			if role != null and roles.has(role):
				t.set_font(n, type, roles[role][0])
		for n in base.get_font_size_list(type):
			var role: StringName = &"label"
			if base.has_font(&"font", type):
				role = ROLE_FILES.get(base.get_font(&"font", type).resource_path.get_file(), &"label")
			var want := int(get("size_" + role))
			var old := base.get_font_size(n, type)
			t.set_font_size(n, type, want if old <= 10 else roundi(want * old / 8.0))
	if roles.has(&"label"):
		t.default_font = roles[&"label"][0]
		t.default_font_size = size_label
	for path: String in theme_colors:
		write_color(t, path, theme_colors[path])
	for path: String in theme_constants:
		var p := path.split("/")
		if p.size() == 3 and p[1] == "constants":
			t.set_constant(p[2], p[0], theme_constants[path])
	# The toggle's track is wider than the pixel one: its text keeps the same air before it (the
	# pixel boxes reserve the 12 px track + their gap on the right).
	var grow := maxi(0, toggle_size.x - 12) + 3
	for n in t.get_stylebox_list(&"UIToggle"):
		var sb := t.get_stylebox(n, &"UIToggle").duplicate() as StyleBox
		sb.content_margin_right += grow
		t.set_stylebox(n, &"UIToggle", sb)
	# Buttons: the pixel pieces push a pressed text 1 px down (their sunken face) and keep a rim at
	# the bottom; a flat pill has neither, so the text sits in the MIDDLE in every state, with more
	# air at the sides (button_pad_x).
	for type in t.get_type_list():
		if not String(type).begins_with("UIButton"):
			continue
		for n in t.get_stylebox_list(type):
			var sb := t.get_stylebox(n, type)
			if sb == null or sb is StyleBoxEmpty:
				continue
			var c := sb.duplicate() as StyleBox
			var mid := roundi((c.content_margin_top + c.content_margin_bottom) / 2.0)
			c.content_margin_top = mid
			c.content_margin_bottom = mid
			c.content_margin_left += button_pad_x
			c.content_margin_right += button_pad_x
			t.set_stylebox(n, type, c)
	# The primary button: bold text in every size of it (its white comes from theme_colors).
	for type in t.get_type_list():
		if not String(type).begins_with("UIButtonPrimary"):
			continue
		if primary_bold and roles.has(&"body_bold"):
			t.set_font(&"font", type, roles[&"body_bold"][0])
	t.set_meta(META_FONTS, kit_fonts)
	return t


## Writes `c` at a color_tokens path ("Type/colors/name" or "Type/styles/name:prop").
static func write_color(t: Theme, path: String, c: Color) -> void:
	var parts := path.split("/")
	if parts.size() != 3:
		return
	if parts[1] == "colors":  # Also a color the theme does not have yet (an override).
		t.set_color(parts[2], parts[0], c)
	elif parts[1] == "styles":
		var cut := parts[2].find(":")
		if cut < 0 or not t.has_stylebox(parts[2].left(cut), parts[0]):
			return
		var box := t.get_stylebox(parts[2].left(cut), parts[0])
		var prop := parts[2].substr(cut + 1)
		if prop in box:
			box.set(prop, c)
