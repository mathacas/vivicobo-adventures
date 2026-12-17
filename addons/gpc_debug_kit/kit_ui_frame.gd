extends Control
## The Debug Kit's UI frame (plan R.6, DK8): the kit draws its windows in "kit px", sized for a
## 360 px tall screen. This Control scales its children so the kit keeps the same share of the
## screen in any game:
##   pixel skin (default): a WHOLE number, so pixel art stays sharp:
##     ui_scale = max(1, floor(visible height / base_height))
##     640x360 pixel-art game (GPC World) = 1 (unchanged: the window already multiplies the base);
##     1920x1080 HD game = 3; 4K = 6.
##   another skin (rule 79, gpc_debug_kit/ui/skin): CONTINUOUS, ui_scale_exact = visible height /
##     base_height (900 px = 2.5). Node scale does not re-rasterize fonts, so the skin's kit-only
##     font copies (theme metadata "kit_skin_fonts") get FontFile.oversampling = that scale.
## Its size is the visible screen divided by the scale, so a FULL_RECT child fills the screen.
## Redone on the viewport's size_changed. Mouse input follows the transform by itself.
## ProjectSettings (all optional): gpc_debug_kit/ui/scale (0 = automatic, else that number, also
## for a skin), gpc_debug_kit/ui/base_height (the kit's reference height, default 360).
## Used by DebugKit (Root) and BugReporter (the Ctrl+B dialog): both call configure(), which takes
## the theme and the scale mode from the statics below (written once by DebugKit._ready).
## Preloaded, no class_name.

const SETTING_SCALE := "gpc_debug_kit/ui/scale"
const SETTING_BASE_HEIGHT := "gpc_debug_kit/ui/base_height"
## The height (kit px) the kit's windows are drawn for.
const BASE_HEIGHT := 360
## The theme metadata listing the skin's kit-only fonts (UISkinTokens.META_FONTS).
const META_FONTS := &"kit_skin_fonts"
## The DS (pixel) theme: the frame is the only kit UI that loads it (configure).
const THEME_PATH := "res://assets/ui/ui_theme.tres"

## The active skin's theme (null = pixel: the DS theme as is). Written once by DebugKit._ready.
static var skin_theme: Theme
## Continuous scale (a skin) instead of a whole one.
static var continuous := false
## Texture filter of a scaled frame under a skin (pixel always uses NEAREST when scaled).
static var filter := CanvasItem.TEXTURE_FILTER_NEAREST

## The scale in use now (whole, >= 1; under a skin = the exact scale rounded).
var ui_scale := 1
## The scale in use now, exact (= ui_scale in pixel).
var ui_scale_exact := 1.0


## The whole scale for a screen `visible_height` px tall (canvas px of the root viewport).
static func scale_for(visible_height: float) -> int:
	var forced := int(ProjectSettings.get_setting(SETTING_SCALE, 0))
	if forced > 0:
		return forced
	var base := maxi(int(ProjectSettings.get_setting(SETTING_BASE_HEIGHT, BASE_HEIGHT)), 1)
	return maxi(1, floori(visible_height / float(base)))


## The continuous scale (a skin) for a screen `visible_height` px tall.
static func exact_scale_for(visible_height: float) -> float:
	var forced := float(ProjectSettings.get_setting(SETTING_SCALE, 0))
	if forced > 0.0:
		return forced
	var base := maxi(int(ProjectSettings.get_setting(SETTING_BASE_HEIGHT, BASE_HEIGHT)), 1)
	return maxf(visible_height / float(base), 0.25)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Takes the kit's theme: the active skin's, else the DS (pixel) theme. Kit windows carry no theme
## of their own (kit_skin_check fails on one), so the frame's always wins. The scale mode is read
## from `continuous` on every fit(). Call before adding it.
func configure() -> void:
	if skin_theme:
		theme = skin_theme
	elif ResourceLoader.exists(THEME_PATH):
		theme = load(THEME_PATH) as Theme


func _enter_tree() -> void:
	var vp := get_viewport()
	if not vp.size_changed.is_connected(fit):
		vp.size_changed.connect(fit)
	fit()


func _exit_tree() -> void:
	var vp := get_viewport()
	if vp and vp.size_changed.is_connected(fit):
		vp.size_changed.disconnect(fit)


## Places the frame over the visible screen at the current scale.
func fit() -> void:
	var v := get_viewport().get_visible_rect()
	if continuous:
		_fit_exact(v)
		return
	ui_scale = scale_for(v.size.y)
	ui_scale_exact = ui_scale
	scale = Vector2(ui_scale, ui_scale)
	if ui_scale == 1:
		# Exactly the old full-rect root (a pixel-art game sees no change).
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		return
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = v.position.round()
	size = (v.size / float(ui_scale)).floor()
	# The skin and the font are scaled up: nearest keeps every pixel square.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## A skin: continuous scale, no rounding; the skin's fonts are re-rasterized at that scale.
func _fit_exact(v: Rect2) -> void:
	ui_scale_exact = exact_scale_for(v.size.y)
	ui_scale = maxi(1, roundi(ui_scale_exact))
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	scale = Vector2(ui_scale_exact, ui_scale_exact)
	position = v.position
	size = v.size / ui_scale_exact
	texture_filter = filter
	set_font_oversampling(ui_scale_exact)


## Re-rasterizes the active skin's kit-only fonts at `exact` (no-op in pixel).
static func set_font_oversampling(exact: float) -> void:
	if skin_theme == null:
		return
	for f: FontFile in skin_theme.get_meta(META_FONTS, []):
		if not is_equal_approx(f.oversampling, exact):
			f.oversampling = exact


## The whole scale of the nearest KitUiFrame above `node` (1 when there is none).
static func scale_above(node: Node) -> int:
	var f := _frame_above(node)
	return int(f.get(&"ui_scale")) if f else 1


## The exact scale of the nearest KitUiFrame above `node` (1.0 when there is none).
static func scale_above_exact(node: Node) -> float:
	var f := _frame_above(node)
	return float(f.get(&"ui_scale_exact")) if f else 1.0


static func _frame_above(node: Node) -> Node:
	var n := node
	while n:
		var s: Script = n.get_script()
		if s and s.resource_path.ends_with("/kit_ui_frame.gd"):
			return n
		n = n.get_parent()
	return null
