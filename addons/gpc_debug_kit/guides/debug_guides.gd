class_name DebugGuides
extends Control
## The kit's guides (docs/arquitetura.md, rule 67: "guides of one place"), drawn over the game in
## the DebugKit layer, in whole screen px of the base viewport, in UIPalette.guide_color():
##   Screen   Center (the cross through the middle: 1 px on an odd size, 2 on an even one),
##            Sides (a vertical line `side_margin` in from the left and from the right edge),
##            Safe box (the screen inset by the safe zone, UIPalette.safe_margin: one margin for every
##            UI; its owner is the HUD's Comp, not this window).
##   Grid     lines every `grid_step` px from the top-left, at half the guides' opacity.
##   Pieces   the box and center lines of every LayoutTunable with guides_on (DebugKit.layout),
##            (the HUD Layout window marks the selected piece).
##   Flags    guides the game draws itself (the HUD pieces, the dialogue box): it registers a named
##            switch here (register_flag) and follows `changed` (on and flag(id)).
## Everything only while `on`: the Guides window's switch, or Ctrl+G (shows / hides them with the
## last settings). Colour and opacity: UIPalette.guide_hue / guide_opacity (saved here too).
## Per machine (rule 66): user://debug_kit.cfg, section "guides" (never in git). The window "Guides"
## (guides_window.tscn) edits it. Never cites the game: only the kit and the DS.

## Something changed (the window shows it).
signal changed

const CFG_PATH := "user://debug_kit.cfg"
const SECTION := "guides"
## The saved fields (all of them, in window order).
const SAVED: Array[StringName] = [&"on", &"center", &"sides", &"side_margin", &"safe_box",
		&"grid", &"grid_step"]
## The grid draws at this part of the guides' opacity (lighter than a guide line).
const GRID_ALPHA := 0.5
## Ctrl+G: guides on / off (README).
const TOGGLE_KEY := KEY_G
## Hidden project setting (README): the guides' line width in base px; 0 (the default) = auto.
const LINE_WIDTH_SETTING := "debug_kit/guides/line_width"
## Auto: about this many SCREEN px at 1080 lines (2 px in Full HD, 4 px in 4K).
const LINE_SCREEN_PX_1080 := 2.0

var on := false:
	set(v):
		on = v
		_changed()
var center := true:
	set(v):
		center = v
		_changed()
var sides := false:
	set(v):
		sides = v
		_changed()
var side_margin := 16:
	set(v):
		side_margin = maxi(v, 0)
		_changed()
var safe_box := false:
	set(v):
		safe_box = v
		_changed()
var grid := false:
	set(v):
		grid = v
		_changed()
var grid_step := 16:
	set(v):
		grid_step = maxi(v, 2)
		_changed()
## Off = never reads or writes user://debug_kit.cfg (a test's own guides).
var persist := true
## Where the pieces come from (DebugKit.layout: anything with pieces() -> Array of LayoutTunable).
var layout: Object

var _loading := false
var _flags := {}  # id -> [title, on]
var _w := 1  # The line width of this draw (line_width()).


func _init() -> void:
	name = "DebugGuides"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var store: Variant = layout
	if store and store.has_signal(&"safe_changed"):
		store.safe_changed.connect(queue_redraw)  # The safe box follows the safe zone.
	if "-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args():
		persist = false  # A test or capture script: the machine's guides never draw over its pictures.
	load_state()


func _process(_delta: float) -> void:
	if on and _pieces_on():
		queue_redraw()  # The pieces move (slides, anchors): follow them every frame while shown.


## Reads the per-machine state (missing keys keep their value).
func load_state() -> void:
	var cfg := ConfigFile.new()
	if not persist or cfg.load(CFG_PATH) != OK:
		return
	_loading = true
	for key: StringName in SAVED:
		if cfg.has_section_key(SECTION, String(key)):
			set(key, cfg.get_value(SECTION, String(key)))
	UIPalette.guide_hue = int(cfg.get_value(SECTION, "hue", UIPalette.guide_hue))
	UIPalette.guide_opacity = float(cfg.get_value(SECTION, "opacity", UIPalette.guide_opacity))
	_loading = false
	queue_redraw()


## Writes the per-machine state, keeping the file's other sections.
func save_state() -> Error:
	if not persist:
		return OK
	var cfg := ConfigFile.new()
	cfg.load(CFG_PATH)
	for key: StringName in SAVED:
		cfg.set_value(SECTION, String(key), get(key))
	for id: StringName in _flags:
		cfg.set_value(SECTION, "flag_" + String(id), _flags[id][1])
	cfg.set_value(SECTION, "hue", UIPalette.guide_hue)
	cfg.set_value(SECTION, "opacity", UIPalette.guide_opacity)
	return cfg.save(CFG_PATH)


## Redraw now (the shared opacity or colour changed); the listeners redraw their own guides too.
func refresh() -> void:
	queue_redraw()
	if not _loading and is_inside_tree():
		save_state()  # The colour and the opacity are remembered too.
	changed.emit()


func _changed() -> void:
	queue_redraw()
	if _loading or not is_inside_tree():
		return
	save_state()
	changed.emit()


func _pieces_on() -> bool:
	if layout == null or not layout.has_method(&"pieces"):
		return false
	for t: LayoutTunable in layout.pieces():
		if t.guides_on:
			return true
	return false


func _draw() -> void:
	if not on:
		return
	_w = line_width()
	var s := Vector2i(size)
	var red := UIPalette.guide_color()
	_draw_pieces(red)
	if grid:
		var g := Color(red, red.a * GRID_ALPHA)
		for x in range(grid_step, s.x, grid_step):
			draw_rect(Rect2(x, 0, _w, s.y), g)
		for y in range(grid_step, s.y, grid_step):
			draw_rect(Rect2(0, y, s.x, _w), g)
	if center:
		_center_lines(Rect2i(Vector2i.ZERO, s), red)
	if sides:
		draw_rect(Rect2(side_margin, 0, _w, s.y), red)
		draw_rect(Rect2(s.x - _w - side_margin, 0, _w, s.y), red)
	if safe_box:
		var m := UIPalette.safe_margin
		_box(Rect2i(Vector2i.ONE * m, s - Vector2i.ONE * 2 * m), red)


## The box and center lines of every piece with its guides on (HUD Layout window).
func _draw_pieces(red: Color) -> void:
	if layout == null or not layout.has_method(&"pieces"):
		return
	for t: LayoutTunable in layout.pieces():
		if t.guides_on and t.target and t.target.is_visible_in_tree():
			var r := Rect2i(t.target.get_global_rect())
			_box(r, red)
			_center_lines(r, red)


## The outline of `r`, `_w` px inside it.
func _box(r: Rect2i, c: Color) -> void:
	if r.size.x <= 2 * _w or r.size.y <= 2 * _w:
		return
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, _w), c)
	draw_rect(Rect2(r.position.x, r.end.y - _w, r.size.x, _w), c)
	draw_rect(Rect2(r.position.x, r.position.y + _w, _w, r.size.y - 2 * _w), c)
	draw_rect(Rect2(r.end.x - _w, r.position.y + _w, _w, r.size.y - 2 * _w), c)


## The vertical and horizontal center lines of `r`, `_w` thick, plus 1 px when the parity differs
## from the size's (1 px wide on an odd size, 2 on an even one at _w 1): always centered on whole px.
func _center_lines(r: Rect2i, c: Color) -> void:
	var lw := _w + ((r.size.x - _w) & 1)
	var lh := _w + ((r.size.y - _w) & 1)
	draw_rect(Rect2(r.position.x + ((r.size.x - lw) >> 1), r.position.y, lw, r.size.y), c)
	draw_rect(Rect2(r.position.x, r.position.y + ((r.size.y - lh) >> 1), r.size.x, lh), c)


# --- Flags: guides drawn by the game itself (registered by name; the kit never knows the game) ---

## Adds a named switch (shown in the Guides window); its saved state wins over `default_on`.
func register_flag(id: StringName, title: String, default_on := true) -> void:
	var on_now := default_on
	var cfg := ConfigFile.new()
	if persist and cfg.load(CFG_PATH) == OK:
		on_now = bool(cfg.get_value(SECTION, "flag_" + String(id), default_on))
	_flags[id] = [title, on_now]
	changed.emit()


## The registered flags, in order: [{id, title, on}].
func flags() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in _flags:
		out.append({id = id, title = _flags[id][0], on = _flags[id][1]})
	return out


## Flag `id` on (an unknown flag = on).
func flag(id: StringName) -> bool:
	return bool(_flags[id][1]) if _flags.has(id) else true


func set_flag(id: StringName, on_now: bool) -> void:
	if not _flags.has(id) or _flags[id][1] == on_now:
		return
	_flags[id][1] = on_now
	_changed()


## Ctrl+G: the guides on / off with the last settings (debug builds: the kit only exists there).
func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == TOGGLE_KEY and k.ctrl_pressed and not k.alt_pressed:
		on = not on
		get_viewport().set_input_as_handled()


# --- Numbers: a value of the game shown in the Guides window (registered; the game owns and saves it) ---

var _numbers := {}  # id -> {title, min, max, tip, get: Callable, set: Callable, saved: WeakRef, key}


## Adds a number the Guides window edits with − + (e.g. the HUD's safe zone: Minimap.safe_margin,
## owned and saved by the game). `getter() -> int`, `setter(v: int)`. `saved` = the owner's
## SavedSettings (rule 52) and `saved_key` = the number's key in it: the Guides window then shows
## Default / Revert / Save for it (Default puts back only this key). Kept weak: the owner may go.
func register_number(id: StringName, title: String, min_v: int, max_v: int, getter: Callable, setter: Callable,
		tip := "", saved: SavedSettings = null, saved_key := "") -> void:
	_numbers[id] = {title = title, min = min_v, max = max_v, tip = tip, get = getter, set = setter,
			saved = weakref(saved) if saved else null, key = saved_key}
	changed.emit()


## The owner's SavedSettings of number `id` (null = none, or its owner is gone).
func number_saved(id: StringName) -> SavedSettings:
	var n: Dictionary = _numbers.get(id, {})
	var ref: WeakRef = n.get("saved") as WeakRef
	return ref.get_ref() as SavedSettings if ref else null


## The key of number `id` in its owner's SavedSettings ("" = none).
func number_key(id: StringName) -> String:
	return String((_numbers.get(id, {}) as Dictionary).get("key", ""))


## The registered numbers, in order: [{id, title, min, max, tip}].
func numbers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in _numbers:
		var n: Dictionary = _numbers[id]
		out.append({id = id, title = n.title, min = n.min, max = n.max, tip = n.tip})
	return out


## Number `id` now (0 when unknown or its owner is gone).
func number(id: StringName) -> int:
	var n: Dictionary = _numbers.get(id, {})
	return int((n.get as Callable).call()) if not n.is_empty() and (n.get as Callable).is_valid() else 0


func set_number(id: StringName, v: int) -> void:
	var n: Dictionary = _numbers.get(id, {})
	if n.is_empty() or not (n.set as Callable).is_valid():
		return
	(n.set as Callable).call(clampi(v, n.min, n.max))
	var saved := number_saved(id)
	if saved:
		saved.refresh()  # The owner's Save lights in every bar bound to it.
	queue_redraw()
	changed.emit()


## The guides' line width in base px: the project setting LINE_WIDTH_SETTING when above 0; else auto,
## about LINE_SCREEN_PX_1080 screen px at 1080 lines growing with the real screen (4K = twice), in
## whole base px (a small pixel-art base keeps 1: the line sits on the pixel grid).
func line_width() -> int:
	var fixed := int(ProjectSettings.get_setting(LINE_WIDTH_SETTING, 0))
	if fixed > 0:
		return fixed
	var base_h := maxf(get_viewport_rect().size.y, 1.0)
	var screen_h := float(DisplayServer.window_get_size().y) if DisplayServer.get_name() != "headless" else base_h
	var screen_per_base := maxf(screen_h / base_h, 1.0)
	var target := LINE_SCREEN_PX_1080 * screen_h / 1080.0
	return maxi(1, roundi(target / screen_per_base))
