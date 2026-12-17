extends CanvasLayer
## The Debug Kit autoload ("DebugKit", docs/arquitetura.md, rules 66 to 68): above the game, below
## the modals. Holds the HUD layout owner (`layout`, also in release: the loader never depends on
## the menu), and, in debug builds only, the bug reporter (Ctrl+B) and the tool snackbar. The guides
## (DebugGuides, step K1) are here; the menu bar and the window host come later (plan K4 / K6).
## Release (`OS.is_debug_build()` false): the node stays empty and no key of it answers.
## Never cites the game (rule 66): only the kit, the DS and SavedSettings / FxConfig / ScreenFit.

## Canvas layer: above the game and the HUD, below the modals and the transition (128).
const LAYER := 100
const THEME_PATH := "res://assets/ui/ui_theme.tres"
## The kit's UI frame: a whole-number scale for HD / 4K games (plan R.6; 1 in a 640x360 game).
const KitUiFrame := preload("res://addons/gpc_debug_kit/kit_ui_frame.gd")
const KitNav := preload("res://addons/gpc_debug_kit/kit_nav.gd")
## The kit's look (rule 79): "pixel" (default, the DS as is) or a skin name, whose tokens are at
## SKIN_PATH (built at runtime, so the kit's closure never pulls a skin into a pixel project).
const SETTING_SKIN := "gpc_debug_kit/ui/skin"
const SKIN_PATH := "res://assets/skins/%s/ui_skin_%s.tres"

## Owner of data/debug/hud_layout.cfg (exists before any HUD piece registers).
var layout := HudLayoutStore.new()
## The window catalog (data/debug/windows.tres). Null in release.
var catalog: DebugWindowCatalog
## The screen guides, grid and pieces' guides (rule 67; window "Guides"). Null in release.
var guides: DebugGuides
## Ctrl+B. Null in release.
var reporter: BugReporter
## Pause, one tick and speed through TimeFlow (rule 70, reason &"debug"). Null in release.
var time: DebugTimeBar
## Keyboard / gamepad navigation of the open kit windows (Ctrl+Tab / pad View; kit_nav.gd). Null in release.
var nav: Control
## Debug build. A test sets it to false BEFORE adding the node to simulate a release build.
var is_debug := OS.is_debug_build()


func _ready() -> void:
	if not is_debug:
		return
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	activate_skin()
	if ResourceLoader.exists(DebugWindowCatalog.DEFAULT_PATH):
		catalog = load(DebugWindowCatalog.DEFAULT_PATH) as DebugWindowCatalog
	# The guides draw over the GAME's screen (its px): never scaled, under the kit's UI.
	guides = DebugGuides.new()
	guides.layout = layout
	add_child(guides)
	# The kit's UI (kit px): scaled by a whole number in an HD / 4K game (ui_scale()).
	var root := KitUiFrame.new()
	root.name = "Root"
	root.configure()  # The skin's theme, or the DS (pixel) one.
	add_child(root)
	# The tool snackbar: a HUD Layout piece (anchor, X / Y, ▶ preview with an example message).
	var snackbar := UISnackbar.new()
	snackbar.name = "ToolSnackbar"
	snackbar.corner = UISnackbar.Corner.BOTTOM_RIGHT
	snackbar.for_tools = true
	var tunable := LayoutTunable.new()
	tunable.name = "LayoutTunable"
	tunable.id = &"tool_snackbar"
	tunable.title = "Tool snackbar"
	tunable.respect_safe = false  # A debug piece: never moves with the game's safe zone.
	tunable.order = 10
	snackbar.add_child(tunable)
	root.add_child(snackbar)
	reporter = BugReporter.new()
	reporter.name = "BugReporter"
	add_child(reporter)
	time = DebugTimeBar.new()
	time.name = "Time"
	add_child(time)
	nav = KitNav.new()
	root.add_child(nav)


## The kit UI's whole scale now (1 in a 640x360 game, 3 at 1920x1080 in an HD game; plan R.6).
func ui_scale() -> int:
	var root := get_node_or_null(^"Root")
	return int(root.get(&"ui_scale")) if root else 1


## Where bug reports go (rule 68): any object with submit(report) -> Dictionary and
## people() -> PackedStringArray. No sink = the outbox (user://bug_reports/). Ignored in release.
func register_sink(sink: Object) -> void:
	if reporter:
		reporter.register_sink(sink)


## The kit UI's exact scale now (= ui_scale() in pixel; continuous under a skin, rule 79).
func ui_scale_exact() -> float:
	var root := get_node_or_null(^"Root")
	return float(root.get(&"ui_scale_exact")) if root else 1.0


## The skin chosen in the Project Settings (rule 79), activated ONCE before any kit UI exists:
## its tokens' activate(base_theme) -> Theme (duck typing: the kit never names a skin class)
## writes the semantic colors, fonts and the draw delegate project-wide and returns the kit's
## theme. Any failure (missing file, old DS seed) = a warning and pixel. Returns the skin in use.
func activate_skin() -> String:
	var skin := String(ProjectSettings.get_setting(SETTING_SKIN, "pixel"))
	if skin == "" or skin == "pixel" or KitUiFrame.skin_theme != null:
		return "pixel" if KitUiFrame.skin_theme == null else skin
	var path := SKIN_PATH % [skin, skin]
	var tokens: Resource = load(path) if ResourceLoader.exists(path) else null
	if tokens == null or not tokens.has_method(&"activate"):
		push_warning("DebugKit: skin \"%s\" not found (%s); using pixel" % [skin, path])
		return "pixel"
	var base: Theme = load(THEME_PATH) as Theme if ResourceLoader.exists(THEME_PATH) else Theme.new()
	var t: Variant = tokens.call(&"activate", base)
	if not t is Theme:
		push_warning("DebugKit: skin \"%s\" needs the DS skin seam (update ds_pixel: UIPalette.apply_skin, UISkin.flat); using pixel" % skin)
		return "pixel"
	KitUiFrame.skin_theme = t
	KitUiFrame.continuous = true
	KitUiFrame.filter = int(tokens.get(&"texture_filter")) as CanvasItem.TextureFilter
	return skin
