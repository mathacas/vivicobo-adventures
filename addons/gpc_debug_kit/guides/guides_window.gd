class_name DebugGuidesWindow
extends VBoxContainer
## The kit's "Guides" window content (rule 66: the scene is only the content; the window and the
## Header come from the host). One place for every guide: it edits DebugKit.guides (DebugGuides),
## per machine, live. One column (Grid under Guides), parameter order of "Layout de painel"
## (docs/design-system.md): a thing's switch, then its number right under it; the look last.
##   top row Default / Revert / Save of the game's numbers (their owners' SavedSettings, as a
##           SavedGroup; hidden into the window's Header by the host)
##   Guides  [legend switch = every guide on / off; also Ctrl+G]
##           Center; Sides, Margin; Safe box (the safe zone: its margin is the HUD Comp's); the game's
##           own guides (DebugGuides flags: HUD pieces, Dialogue box...); Color (red / blue /
##           green), Opacity
##   Grid    On, Step
## Never cites the game: only the kit and the DS.

## Slider id -> [label, min, max, step, tooltip].
const SLIDERS := {
	"side_margin": ["Margin", 0, 160, 1, "Sides: distance of each line from its screen edge (px)"],
	"opacity": ["Opacity", 0.0, 1.0, 0.1, "Opacity of every guide (0 to 1)"],
	"grid_step": ["Step", 2, 64, 1, "Grid: one line every this many px, from the top-left"],
}
## Switch id -> [label, tooltip].
const SWITCHES := {
	"center": ["Center", "The cross through the middle of the screen (half its width and height)"],
	"sides": ["Sides", "A vertical line Margin px in from the left and from the right edge"],
	"safe_box": ["Safe box", "The safe zone: the screen inset by its margin (HUD > Comp > Screen > Safe zone)"],
	"grid": ["On", "A grid of lines every Step px (lighter than the guides)"],
}

## What it edits (found on ready: /root/DebugKit's guides; a test may set it before).
var guides: DebugGuides
var blocks: Array[UIFxBlock] = []
var guides_block: UIFxBlock
var sliders := {}  # id -> UISlider
var switches := {}  # id -> UIToggleSwitch (flags: "flag:<id>")
var hue_pick: UIColorChoice
var _flags_shown: Array[StringName] = []
var _numbers_shown: Array[StringName] = []
## Default / Revert / Save of the game's numbers (e.g. the safe zone): a SavedGroup over the
## SavedSettings of their owners (rule 52). The guides themselves are per machine (no Save).
var top: UIFxPanelTop
var saved_group: SavedGroup
var _owners: Array[SavedSettings] = []


func _init() -> void:
	name = "Guides"
	add_theme_constant_override(&"separation", UIPalette.SPACE_XXL)


func _ready() -> void:
	if guides == null:
		var kit := get_node_or_null(^"/root/DebugKit")
		guides = kit.get(&"guides") as DebugGuides if kit else null
	top = UIFxPanelTop.new()
	top.master_text = ""
	add_child(top)
	top.refresh()
	top.save_bar.default_requested.connect(_on_default)
	_build.call_deferred()  # After the game registered its flags and numbers (the HUD's _ready).


## The kit's host binds Default / Revert / Save here (rule 66).
func debug_saved() -> SavedGroup:
	return saved_group


## The owners of the registered numbers changed (the HUD came, left or came back): one group again.
func _sync_owners() -> void:
	var owners: Array[SavedSettings] = []
	if guides:
		for n: Dictionary in guides.numbers():
			var s := guides.number_saved(n.id)
			if s and not owners.has(s):
				owners.append(s)
	if saved_group and owners == _owners:
		return
	if saved_group:
		saved_group.unbind()
	_owners = owners
	saved_group = SavedGroup.new(owners)
	saved_group.bind(top.save_bar)


## Default puts back only the numbers' own keys (never the rest of their owners' files).
func _on_default() -> void:
	if guides == null:
		return
	for n: Dictionary in guides.numbers():
		var s := guides.number_saved(n.id)
		var key := guides.number_key(n.id)
		if s and key != "":
			s.to_factory([key])
	guides.queue_redraw()
	guides.changed.emit()


func _build() -> void:
	guides_block = _block("Guides")
	guides_block.has_switch = true
	guides_block.switch.text = ""
	guides_block.switch.tooltip_text = "Every guide on / off, with the settings below (also Ctrl+G)"
	guides_block.switch.toggled.connect(func(on: bool) -> void:
		if guides:
			guides.on = on)
	_switch(guides_block, "center")
	_switch(guides_block, "sides")
	_slider(guides_block, "side_margin")
	_switch(guides_block, "safe_box")
	if guides:
		for n: Dictionary in guides.numbers():
			_number(n)
		for f: Dictionary in guides.flags():
			_flag(f)
	hue_pick = UIColorChoice.new()
	hue_pick.colors = UIPalette.GUIDE_HUES
	hue_pick.names = UIPalette.GUIDE_HUE_NAMES
	hue_pick.tooltip_text = "Colour of every guide"
	hue_pick.color_selected.connect(func(i: int) -> void:
		UIPalette.guide_hue = i
		if guides:
			guides.refresh())
	guides_block.add_param("Color", hue_pick, hue_pick.tooltip_text)
	_slider(guides_block, "opacity")
	var grid := _block("Grid")
	_switch(grid, "grid")
	_slider(grid, "grid_step")
	UIFxBlock.align(blocks)
	if guides:
		guides.changed.connect(_sync)
	visibility_changed.connect(_sync)
	_sync()


func _block(title: String) -> UIFxBlock:
	var blk := UIFxBlock.new()
	blk.title = title
	blk.has_switch = false
	blk.has_eye = false
	blk.has_mask = false
	blk.params_per_row = 1
	if UISkin.flat and not blocks.is_empty():  # A skin's frameless sections: a thin line between them.
		var line := UIDivider.new()
		line.horizontal = true
		line.inset = 0
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(line)
	add_child(blk)
	blocks.append(blk)
	return blk


func _switch(blk: UIFxBlock, id: String) -> void:
	var spec: Array = SWITCHES[id]
	var sw := UIToggleSwitch.new()
	sw.tooltip_text = spec[1]
	sw.toggled.connect(func(on: bool) -> void:
		if guides:
			guides.set(id, on))
	blk.add_param(spec[0], sw, spec[1])
	switches[id] = sw


## A number the game owns (DebugGuides.register_number), e.g. the safe zone: − + right under its guide.
func _number(n: Dictionary) -> void:
	var id: StringName = n.id
	var s := UIFxBlock.make_slider(n.min, n.max, 1, true)
	s.decimals = 0
	s.value_changed.connect(func(v: float) -> void:
		if guides:
			guides.set_number(id, roundi(v)))
	guides_block.add_param(String(n.title), s, String(n.tip))
	sliders["num:" + String(id)] = s
	_numbers_shown.append(id)

## A guide the game draws itself (DebugGuides flag), e.g. the HUD pieces' or the dialogue box's.
func _flag(f: Dictionary) -> void:
	var id: StringName = f.id
	var sw := UIToggleSwitch.new()
	sw.tooltip_text = "%s: its own guides" % f.title
	sw.toggled.connect(func(on: bool) -> void:
		if guides:
			guides.set_flag(id, on))
	guides_block.add_param(String(f.title), sw, sw.tooltip_text)
	switches["flag:" + String(id)] = sw
	_flags_shown.append(id)


func _slider(blk: UIFxBlock, id: String) -> void:
	var spec: Array = SLIDERS[id]
	var whole: bool = spec[3] >= 1
	var s := UIFxBlock.make_slider(spec[1], spec[2], spec[3], whole)
	s.decimals = 0 if whole else 1
	s.value_changed.connect(func(v: float) -> void:
		if guides == null:
			return
		if id == "opacity":
			UIPalette.guide_opacity = v
			guides.refresh()
		else:
			guides.set(id, roundi(v)))
	blk.add_param(spec[0], s, spec[4])
	sliders[id] = s


## Every control from the guides (no signal back); a thing's number grays while it is off.
func _sync() -> void:
	if guides == null or guides_block == null:
		return
	_sync_owners()
	if guides.flags().size() != _flags_shown.size():  # The game registered a flag after this opened.
		for f: Dictionary in guides.flags():
			if not _flags_shown.has(f.id):
				_flag(f)
		UIFxBlock.align(blocks)
	guides_block.switch.set_pressed_no_signal(guides.on)
	for id: String in switches:
		var on: bool = guides.flag(StringName(id.substr(5))) if id.begins_with("flag:") else bool(guides.get(id))
		(switches[id] as UIToggleSwitch).set_pressed_no_signal(on)
	hue_pick.set_selected_no_signal(UIPalette.guide_hue)
	for id: String in sliders:
		var s: UISlider = sliders[id]
		s.set_block_signals(true)
		if id.begins_with("num:"):
			s.value = guides.number(StringName(id.substr(4)))
		else:
			s.value = UIPalette.guide_opacity if id == "opacity" else float(guides.get(id))
		s.set_block_signals(false)
		s.call(&"_sync_field")  # Without the signal the field and the − + keep the old value.
		s.call(&"_sync_steps")
		s.queue_redraw()
	var deps := {"side_margin": "sides", "grid_step": "grid"}
	for id: String in deps:
		var blk: UIFxBlock = blocks[1] if id == "grid_step" else blocks[0]
		blk.set_control_enabled(sliders[id], bool(guides.get(deps[id])))
