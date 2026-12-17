class_name UIPalette
extends RefCounted
## The ONE place for UI colors, spacing and sizes (design system: docs/design-system.md).
## The UI theme (assets/ui/ui_theme.tres) is built from these by tools/ui_design/build_theme.gd:
## change a color here, run that tool, and every menu follows.
## Colors in TWO LAYERS (docs/arquitetura.md, rules 72 and 73; DS "Tokens de cor"):
##   RAW: Palette (scripts/core/palette.gd, GENERATED from the Paleta Vivi .hex by
##        tools/palette/palette_sync.gd): the 128 colors by position, GRAY_0 ... PEACH_7.
##   SEMANTIC: below, what a color is FOR (ACCENT, TEXT, SURFACE, DANGER...), each one a Palette
##        color (with alpha when needed). TOKENS lists them (name, color, raw name, use in pt-BR): the
##        "Cores" page of the DS shows it. UI code uses ONLY the semantic names.
## The older role names (INK, YELLOW, TEXT_SOFT...) stay as aliases of the same values until each file
## is touched; new code does not use them.
## The semantic colors (and aliases), TOKENS and FONTS are `static var` holding the pixel values
## (docs/arquitetura.md, rules 73 and 79): a project-wide skin replaces them ONCE at boot through
## apply_skin(), before any UI exists (only the Debug Kit's skin activation calls it). Never live.
## Spacing and sizes stay `const` (kit px: the frame scales them).

# --- SEMANTIC: what each color is for (new code uses these) ---
static var ACCENT := Palette.YELLOW_4  ## Hover, focus, selected, the marked toggle, values.
static var ON_ACCENT := Palette.GRAY_1  ## Text and icons ON the accent (marked toggle, yellow banner).
static var TEXT := Palette.GRAY_7  ## Main text.
static var TEXT_MUTED := Palette.SLATE_5  ## Secondary text: captions, tab titles, subgroup names.
static var TEXT_DISABLED := Palette.GRAY_3  ## Disabled text.
static var TEXT_ON_LIGHT := Palette.GRAY_1  ## Text on a light surface (primary button, light panel).
static var TEXT_CHANGED := Palette.BLUE_5  ## Tool row name whose value differs from the official / factory one.
static var TEXT_BODY := Palette.SLATE_6  ## Running text (UIBody: item descriptions, long text).
static var SELECTION := Color(Palette.YELLOW_4, 0.5)  ## Selected text in a field (half the accent).
static var SURFACE := Palette.GRAY_1  ## Panels, lists, the window body.
static var SURFACE_RAISED := Palette.GRAY_2  ## Dark buttons, tabs: one step above the surface.
static var SURFACE_LIGHT := Palette.SLATE_6  ## Pressed light buttons, the knob's shade.
static var BORDER := Palette.GRAY_3  ## Borders of dark buttons.
static var OUTLINE := Palette.GRAY_1  ## Outlines, rims, digits on light discs.
static var SELECTED := Palette.YELLOW_4  ## The picked item (same as the accent today).
static var SUCCESS := Palette.GREEN_3  ## ON (toggle track), success, saved.
static var SUCCESS_DARK := Palette.GREEN_2  ## The darker green (toggle track shade).
static var DANGER := Palette.RED_4  ## Danger, error, destructive.
static var DANGER_DARK := Palette.RED_1  ## OFF (toggle track).
static var INFO := Palette.BLUE_5  ## Info, links.
static var SHADOW := Color(Palette.GRAY_0, 0.5)  ## Hard shadows (half black).
static var FLOAT_SHADOW := Palette.GRAY_0  ## The "floating" panel shadow (UIFloatShadow): opaque, hard.
static var DEBUG_STRIP := Palette.PURPLE_2  ## The strip of a debug window's Header.
static var DEBUG_MARK := Palette.GREEN_5  ## The bug icon on that strip.
static var SHOWCASE := Palette.SAGE_4  ## Showcase backdrop (Design System, galleries): not used in game UI.
## The semantic tokens, in the order the DS shows them: [name, color, raw name, what it is for].
static var TOKENS := [
	["ACCENT", ACCENT, "YELLOW_4", "Destaque: hover, foco, selecionado, botão marcado, valores"],
	["ON_ACCENT", ON_ACCENT, "GRAY_1", "Texto e ícone EM CIMA do destaque (botão marcado, banner)"],
	["TEXT", TEXT, "GRAY_7", "Texto principal"],
	["TEXT_MUTED", TEXT_MUTED, "SLATE_5", "Texto secundário: legenda, título de aba, subgrupo"],
	["TEXT_DISABLED", TEXT_DISABLED, "GRAY_3", "Texto desativado"],
	["TEXT_ON_LIGHT", TEXT_ON_LIGHT, "GRAY_1", "Texto em superfície clara (botão primário, painel claro)"],
	["TEXT_CHANGED", TEXT_CHANGED, "BLUE_5", "Nome de linha de ferramenta com valor diferente do oficial"],
	["TEXT_BODY", TEXT_BODY, "SLATE_6", "Texto corrido (UIBody: descrição de item, texto longo)"],
	["SELECTION", SELECTION, "YELLOW_4", "Texto selecionado num campo (destaque a 50%)"],
	["SURFACE", SURFACE, "GRAY_1", "Fundo de painel, lista, corpo da janela"],
	["SURFACE_RAISED", SURFACE_RAISED, "GRAY_2", "Botão escuro, aba: um degrau acima do fundo"],
	["SURFACE_LIGHT", SURFACE_LIGHT, "SLATE_6", "Botão claro apertado, sombra do botão do toggle"],
	["BORDER", BORDER, "GRAY_3", "Borda de botão escuro"],
	["OUTLINE", OUTLINE, "GRAY_1", "Contorno, aro, número em disco claro"],
	["SELECTED", SELECTED, "YELLOW_4", "Item escolhido (hoje igual ao destaque)"],
	["SUCCESS", SUCCESS, "GREEN_3", "Ligado (trilho do toggle), sucesso, salvo"],
	["SUCCESS_DARK", SUCCESS_DARK, "GREEN_2", "Verde escuro (sombra do trilho)"],
	["DANGER", DANGER, "RED_4", "Perigo, erro, destrutivo"],
	["DANGER_DARK", DANGER_DARK, "RED_1", "Desligado (trilho do toggle)"],
	["INFO", INFO, "BLUE_5", "Informação, link"],
	["SHADOW", SHADOW, "GRAY_0", "Sombra dura (preto a 50%)"],
	["FLOAT_SHADOW", FLOAT_SHADOW, "GRAY_0", "Sombra de painel flutuando (UIFloatShadow), opaca"],
	["DEBUG_STRIP", DEBUG_STRIP, "PURPLE_2", "Faixa do Header de janela de debug"],
	["DEBUG_MARK", DEBUG_MARK, "GREEN_5", "Ícone de bug nessa faixa"],
	["SHOWCASE", SHOWCASE, "SAGE_4", "Fundo da vitrine e das galerias (nunca no jogo)"],
]

## Category hues (a list, not one role: schedule blocks picked by key hash, UIRoutineTimeline):
## one per ramp, never red (red = the warning). CATEGORY_NIGHT = the night tone of each, a step
## (two for orange, as before) down the same ramp.
const CATEGORY: Array[Color] = [Palette.BLUE_5, Palette.GREEN_3, Palette.YELLOW_3, Palette.TEAL_4,
		Palette.PURPLE_4, Palette.ROSE_4, Palette.ORANGE_4, Palette.OLIVE_4]
const CATEGORY_NIGHT: Array[Color] = [Palette.BLUE_4, Palette.GREEN_2, Palette.YELLOW_2, Palette.TEAL_3,
		Palette.PURPLE_3, Palette.ROSE_3, Palette.ORANGE_2, Palette.OLIVE_3]

# --- Older role names (aliases: the same values; new code uses the semantic names above) ---
static var INK := Palette.GRAY_1  ## Darkest: text on light buttons, outlines, panel backgrounds.
static var SHADE := Palette.GRAY_2  ## Dark buttons, tab background.
static var MUTED := Palette.GRAY_3  ## Borders of dark buttons, disabled things.
static var SOFT := Palette.SLATE_5  ## Secondary text (tab titles, captions).
static var LIGHT := Palette.SLATE_6  ## Pressed light buttons, knob shade.
static var WHITE := Palette.GRAY_7  ## Light buttons, frames, main text.
static var GREEN := Palette.GREEN_3  ## ON (toggle track), success.
static var GREEN_DARK := Palette.GREEN_2
static var RED_DARK := Palette.RED_1  ## OFF (toggle track).
static var RED := Palette.RED_4  ## Danger / error.
static var YELLOW := Palette.YELLOW_4  ## Hover / focus highlight, selected.
static var BLUE := Palette.BLUE_5  ## Info / links.
static var PANEL_BG := Color(Palette.GRAY_1, 0.9)  ## SURFACE at 90%: group panels.
static var TAB_BG := SURFACE  ## Group tab (same as the panel, it grows out of it).
static var TEXT_DARK := TEXT_ON_LIGHT
static var TEXT_SOFT := TEXT_MUTED
static var HOVER := ACCENT
static var CANVAS := SHOWCASE

# --- Palette ramps (state colors: hover, disabled, auto highlight / shadow) ---
## How many ramp steps each state moves the color (Paleta Vivi, ramps dark -> light).
const STEP_HOVER := 1  ## Hover: 1 step lighter.
const STEP_DISABLED := -1  ## Disabled: 1 step darker (dimmer).
const STEP_HIGHLIGHT := 1  ## Automatic light line on top.
const STEP_SHADOW := -1  ## Automatic lip at the bottom.

static var _snap_cache := {}

## Debug guides (the lines of every Guides toggle): their hue (red, blue or green: the swatch beside
## each Guides toggle cycles it) and the shared opacity (the stepper, 0..1 in 0.1 steps); never
## saved. Red is the default. "Guias de debug" in the DS.
const GUIDE_HUES: Array[Color] = [Color(1, 0, 0), Color(0.2, 0.45, 1), Color(0, 0.9, 0.25)]
const GUIDE_HUE_NAMES: Array[String] = ["Red", "Blue", "Green"]
const GUIDE_OPACITY_DEFAULT := 0.6
static var guide_opacity := GUIDE_OPACITY_DEFAULT
## Index in GUIDE_HUES (0 = red).
static var guide_hue := 0
## The screen's safe zone: a margin on every side (base px) that the HUD corner (Comp), the notices and
## every future UI keep inside. Set by its owner (Minimap.safe_margin, HUD > Comp > Screen, saved in
## minimap.cfg); read by whoever places itself from a screen edge. 0 = the screen's edge.
static var safe_margin := 0


## The guides' colour now: GUIDE_HUES[guide_hue] at guide_opacity.
static func guide_color() -> Color:
	return Color(GUIDE_HUES[clampi(guide_hue, 0, GUIDE_HUES.size() - 1)], guide_opacity)


## `c` moved `steps` places along ITS ramp of the Paleta Vivi (+ = lighter, - = darker),
## clamped at the ramp ends. A color outside the palette snaps to the nearest one first, so the
## result is always a palette color. Alpha is kept. Under a skin (apply_skin), a color outside the
## palette is returned as is (a skin's colors are not Paleta Vivi colors).
static func ramp_step(c: Color, steps: int) -> Color:
	if skinned and not _in_palette(c):
		return c
	var at := _ramp_index(c)
	var ramp: Array = UIColorPicker.ramps()[at.x]
	var i: int = at.y
	var dir := signi(steps)
	for _n in absi(steps):
		var j := i + dir
		# Skip empty slots (alpha 0) at the end of an incomplete ramp.
		while j >= 0 and j < ramp.size() and (ramp[j] as Color).a == 0.0:
			j += dir
		if j < 0 or j >= ramp.size():
			break
		i = j
	var out: Color = ramp[i]
	out.a = c.a
	return out


## The palette color nearest to `c` (alpha kept).
static func snap(c: Color) -> Color:
	var at := _ramp_index(c)
	var out: Color = UIColorPicker.ramps()[at.x][at.y]
	out.a = c.a
	return out


## True when `c` (alpha ignored) is exactly a palette color.
static func _in_palette(c: Color) -> bool:
	var at := _ramp_index(c)
	var p: Color = UIColorPicker.ramps()[at.x][at.y]
	return Vector3(p.r - c.r, p.g - c.g, p.b - c.b).length_squared() < 1e-6


## A semantic color (or alias) by name, as it is now (pixel values, or the skin's). null = unknown.
static func token(token_name: String) -> Variant:
	if not _COLOR_NAMES.has(token_name):
		return null
	return (UIPalette as Script).get(token_name)


## Replaces the semantic colors and fonts ONCE at boot (docs/arquitetura.md, rule 79; only the
## Debug Kit's skin activation calls it, before any UI exists). `colors`: token name -> Color (an
## alias not given follows its semantic token, _ALIAS_OF); `fonts`: FONTS rows to add or replace
## (row[0] may be a Font instead of a path). Returns the names it did not know.
static func apply_skin(colors: Dictionary, fonts: Dictionary) -> PackedStringArray:
	var unknown := PackedStringArray()
	var s := UIPalette as Script
	for k: Variant in colors:
		var n := String(k)
		if _COLOR_NAMES.has(n) and colors[k] is Color:
			s.set(n, colors[k])
		else:
			unknown.append(n)
	for alias: String in _ALIAS_OF:
		if not colors.has(alias) and not colors.has(StringName(alias)):
			var src: Array = _ALIAS_OF[alias]
			var c: Color = s.get(src[0])
			if src.size() > 1:
				c.a = float(src[1])
			s.set(alias, c)
	for row: Array in TOKENS:
		row[1] = s.get(row[0])
	for k: Variant in fonts:
		FONTS[String(k)] = fonts[k]
	UIFonts._cache.clear()
	skinned = true
	return unknown


## True after apply_skin (a skin replaced the pixel values).
static var skinned := false
## Every color name apply_skin may set (semantic tokens first, then the old aliases).
const _COLOR_NAMES: PackedStringArray = ["ACCENT", "ON_ACCENT", "TEXT", "TEXT_MUTED", "TEXT_DISABLED",
		"TEXT_ON_LIGHT", "TEXT_CHANGED", "TEXT_BODY", "SELECTION", "SURFACE", "SURFACE_RAISED",
		"SURFACE_LIGHT", "BORDER", "OUTLINE", "SELECTED", "SUCCESS", "SUCCESS_DARK", "DANGER",
		"DANGER_DARK", "INFO", "SHADOW", "FLOAT_SHADOW", "DEBUG_STRIP", "DEBUG_MARK", "SHOWCASE",
		"INK", "SHADE", "MUTED", "SOFT", "LIGHT", "WHITE", "GREEN", "GREEN_DARK", "RED_DARK", "RED",
		"YELLOW", "BLUE", "PANEL_BG", "TAB_BG", "TEXT_DARK", "TEXT_SOFT", "HOVER", "CANVAS",
		"DEBUG_TINT", "DEBUG_ICON"]
## Old alias -> [the semantic token it follows under a skin, alpha (optional)].
const _ALIAS_OF := {
	"INK": ["TEXT_ON_LIGHT"], "SHADE": ["SURFACE_RAISED"], "MUTED": ["BORDER"], "SOFT": ["TEXT_MUTED"],
	"LIGHT": ["SURFACE_LIGHT"], "WHITE": ["TEXT"], "GREEN": ["SUCCESS"], "GREEN_DARK": ["SUCCESS_DARK"],
	"RED_DARK": ["DANGER_DARK"], "RED": ["DANGER"], "YELLOW": ["ACCENT"], "BLUE": ["INFO"],
	"PANEL_BG": ["SURFACE", 0.9], "TAB_BG": ["SURFACE"], "TEXT_DARK": ["TEXT_ON_LIGHT"],
	"TEXT_SOFT": ["TEXT_MUTED"], "HOVER": ["ACCENT"], "CANVAS": ["SHOWCASE"],
	"DEBUG_TINT": ["DEBUG_STRIP"], "DEBUG_ICON": ["DEBUG_MARK"],
}


## (ramp, index in the ramp) of the palette color nearest to `c` (RGB distance).
static func _ramp_index(c: Color) -> Vector2i:
	var key := c.to_html(false)
	if _snap_cache.has(key):
		return _snap_cache[key]
	var best := Vector2i.ZERO
	var best_d := INF
	var ramps := UIColorPicker.ramps()
	for r in ramps.size():
		for i in (ramps[r] as Array).size():
			var p: Color = ramps[r][i]
			if p.a == 0.0:
				continue
			var d := Vector3(p.r - c.r, p.g - c.g, p.b - c.b).length_squared()
			if d < best_d:
				best_d = d
				best = Vector2i(r, i)
	_snap_cache[key] = best
	return best


# --- Spacing (pixels of the 640x360 BASE: 1 art pixel = 1 base pixel; ScreenFit scales it x2, x3...) ---
## GAPS between controls. Everything is a whole number of pixels.
const SPACE_XS := 1
const SPACE_S := 1
const SPACE_M := 2
const SPACE_L := 3
const SPACE_XL := 4
const SPACE_XXL := 6  ## Between cards / blocks of a page, and big columns.
const SPACE_SECTION := 12  ## Between the sections of a long page (Design System).
## Above a SUBGROUP title ("Anatomia de painel", level 3): more than between rows (SPACE_M), so
## each subgroup reads as a group; no divider (the title already names it).
const SUBGROUP_GAP := SPACE_XXL

## PADDING (air inside a component, between its border and its text), in base pixels (= art
## pixels). Use these in every component and theme margin.
const PAD_XS := 1  ## Tight: icon in a small button.
const PAD_S := 2  ## Default: text vs border above/below; lines of text; group body.
const PAD_M := 3  ## Text vs border left/right in buttons, fields, lists.
const PAD_L := 4  ## Panels and toasts (header, snackbar).
const PAD_XL := 6  ## Big panels (banner, light panel, menus).
const PAD_XXL := 8  ## Page edge (full-screen menus, Design System).

# --- Debug windows ("Anatomia de painel": tells a debug / tool window from a game one at a glance) ---
## The purple strip across the top of a DEBUG window's Header (Paleta Vivi purple ramp; its light
## line on top = 1 ramp step up). Theme: UIWindowHeader > tint_color. Game headers have none.
static var DEBUG_TINT := DEBUG_STRIP
## How far the strip goes down from the window's top edge (base px; covers the Header row).
## Theme: UIWindowHeader > tint_height (0 = no strip).
const DEBUG_TINT_HEIGHT := 20
## The Header icon's color (the bug on the purple strip: light green of the Paleta Vivi).
## Theme: UIWindowHeader > icon_color.
static var DEBUG_ICON := DEBUG_MARK
## Room between the bottom of a strip and the window's content (base px).
const TINT_GAP := SPACE_XL

# --- Fonts ---
## Each font the UI can use, at its NATIVE size (1 font pixel = whole screen pixels), with the
## REAL place of its capitals, measured by tools/ui_design/measure_fonts.tscn:
##   [path, size, cap_top (px from the line top to the top of "H"), cap_height, line height,
##    above (ink of accents above the capitals), below (ink of ç, g, p below them),
##    weight (0 = as is; 700 = bold, for fonts with a weight axis like Tiny5)]
## UIFonts trims every font's line box to exactly its capitals (cap_top .. cap_top+cap_height),
## so any box, icon or switch centered on a text row is centered on the DRAWN letters.
## Licenses: docs/design-system.md ("Fontes: origem e licença"); OFL.txt next to each font.
static var FONTS := {
	# The game font (chosen by the user): Tiny5, OFL, Google Fonts, at its native 8 (decision
	# #17: ALL text is Tiny5 8; hierarchy by bold and color, not by size).
	"Tiny5 Bold": ["res://assets/fonts/Tiny5.ttf", 8, 2, 5, 9, 2, 2, 700],
	"Tiny5": ["res://assets/fonts/Tiny5.ttf", 8, 2, 5, 9, 2, 2, 0],
	"Tiny5 Body": ["res://assets/fonts/Tiny5.ttf", 8, 2, 5, 9, 2, 2, 0],
	"Tiny5 Body Bold": ["res://assets/fonts/Tiny5.ttf", 8, 2, 5, 9, 2, 2, 700],
	# Other candidates (for the gallery's font picker only).
	"Silkscreen": ["res://assets/fonts/candidates/Silkscreen-Regular.ttf", 8, 4, 5, 11, 3, 2, 0],
	"Pixelify Sans": ["res://assets/fonts/candidates/PixelifySans.ttf", 10, 4, 6, 13, 3, 2, 0],
	"Jersey 10": ["res://assets/fonts/candidates/Jersey10-Regular.ttf", 10, 4, 5, 12, 3, 2, 0],
	# Round 4 (planos/fontes-densidade.md): body-size candidates, 7 to 9 px capitals.
	# Kenney Pixel / Mini draw the accented LOWERCASE as capitals (the font itself, not a fallback).
	"Kenney Pixel": ["res://assets/fonts/candidates/KenneyPixel.ttf", 16, 3, 7, 12, 3, 2, 0],
	"Kenney Mini": ["res://assets/fonts/candidates/KenneyMini.ttf", 8, 3, 5, 10, 3, 2, 0],
	"Departure Mono": ["res://assets/fonts/candidates/DepartureMono-Regular.otf", 11, 3, 8, 14, 3, 3, 0],
	"VT323": ["res://assets/fonts/candidates/VT323-Regular.ttf", 16, 4, 9, 17, 4, 3, 0],
	"Micro 5": ["res://assets/fonts/candidates/Micro5-Regular.ttf", 10, 3, 5, 11, 2, 3, 0],
	# Round 5: Fusion Pixel 10 = Bloomtown's metrics (7 / 5), Fusion Pixel 12 = Eastward's (9 / 6).
	"Fusion Pixel 10": ["res://assets/fonts/fusion_pixel_10.fnt", 10, 4, 7, 14, 3, 3, 0],
	"Fusion Pixel 12": ["res://assets/fonts/fusion_pixel_12.fnt", 12, 4, 9, 16, 3, 3, 0],
	"Jersey 15": ["res://assets/fonts/candidates/Jersey15-Regular.ttf", 15, 4, 8, 16, 3, 3, 0],
}
## Font families the user can pick (gallery "Font" + SALVAR → UISettings.font_family):
## family -> [font for controls and titles, font for labels]. Body text stays Tiny5 8.
const FAMILIES := {
	"Tiny5": ["Tiny5 Bold", "Tiny5"],
	"Silkscreen": ["Silkscreen", "Silkscreen"],
	"Pixelify Sans": ["Pixelify Sans", "Pixelify Sans"],
	"Jersey 10": ["Jersey 10", "Jersey 10"],
	"Kenney Pixel": ["Kenney Pixel", "Kenney Pixel"],
	"Kenney Mini": ["Kenney Mini", "Kenney Mini"],
	"Departure Mono": ["Departure Mono", "Departure Mono"],
	"VT323": ["VT323", "VT323"],
	"Micro 5": ["Micro 5", "Micro 5"],
	"Fusion Pixel 10": ["Fusion Pixel 10", "Fusion Pixel 10"],
	"Fusion Pixel 12": ["Fusion Pixel 12", "Fusion Pixel 12"],
	"Jersey 15": ["Jersey 15", "Jersey 15"],
}
## Defaults (when no UISettings): controls (buttons, switches, fields) and TITLES.
## Controls (buttons, switches, fields) and TITLES.
const TEXT_FONT := "Tiny5 Bold"
## Labels / subtitles next to controls.
const LABEL_FONT := "Tiny5"
## Running text (dialogue lines, descriptions): small.
const BODY_FONT := "Tiny5 Body"
const BODY_BOLD_FONT := "Tiny5 Body Bold"
## Tabs, captions, tooltips: the label font too (decision #17: no smaller font in the 640x360
## base; they stand apart by color and CAPITALS).
const SMALL_FONT := LABEL_FONT

# --- Sizes ---
## Text font size (size of TEXT_FONT).
const FONT_SIZE := 8
## Pixel art icons / sheet buttons: 1 art pixel = 1 base pixel.
const ICON_SCALE := 1
## Toggle switch: the skin track (12x7 art px).
const TOGGLE_SIZE := Vector2i(12, 7)
## Height of a text button / toggle row: border 1 + accent room 2 + air 1 + 5 px caps + PAD_S
## + lip 2 (= the theme button margins 4 + 5 + 4).
const ROW_HEIGHT := 13
## Group tab height: border 1 + light line 1 + air 1 + 5 px caps + 1 below (2026-11-14: +1 px,
## the text had no air under the light line).
const TAB_HEIGHT := 9
## Label column of a tool panel (FX blocks, choice rows): the MINIMUM. The column grows to the
## longest name of the panel up to LABEL_COLUMN_MAX (the same for every row: still aligned),
## first taking room from the tracks (down to TRACK_COLUMN_MIN); past the cap the name is cut.
const LABEL_COLUMN := 40
const LABEL_COLUMN_MAX := 64
const TRACK_COLUMN_MIN := 20
## The other columns of a PARAMETER ("Anatomia de painel", the line with everything):
##   [☑] Name (LABEL_COLUMN) | track (TRACK_COLUMN) | value (VALUE_COLUMN) | [−][+] (STEP_COLUMN)
## Every FX block uses them, so tracks and values sit on the same x in the whole window whatever
## the names (a name that doesn't fit is cut with "…" and shown whole in its tooltip).
const TRACK_COLUMN := 30
const VALUE_COLUMN := 22
const STEP_COLUMN := 19  ## = UIStepButtons.WIDTH.
## Room between the parts of a parameter (track, value, − +) and between grid columns.
const PARAM_GAP := SPACE_M
const GRID_GAP := SPACE_L
## The control part (track + value + − +) and a whole parameter column (name + control).
const CONTROL_COLUMN := TRACK_COLUMN + PARAM_GAP + VALUE_COLUMN + PARAM_GAP + STEP_COLUMN
const PARAM_COLUMN := LABEL_COLUMN + GRID_GAP + CONTROL_COLUMN
