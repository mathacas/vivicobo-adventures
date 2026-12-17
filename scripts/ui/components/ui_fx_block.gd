@tool
class_name UIFxBlock
extends UIGroupPanel
## One block of an FX panel, ALWAYS with the same rows in the same order (planos/cosmic.md, 5 and
## 10; docs/design-system.md, "Layout de painel"):
##   [● On]  colors ...                         [eye]   switch, colors, "Show area" in the corner
##   Mask    [ All ][ Center ][ Edges ]                 where it acts (own mask only)
##   Shape   [ Circle ][ Rect ]
##   Width   ▬▬● [1.00]      ┐  Feather  ▬●▬ [0.35]       size section: 2 columns (column 1 =
##   Height  ▬▬● [1.00] [lock]┘ Curve    ▬●▬ [1.00]       Width, Height, add_size_param(0);
##   ─────────                                            column 2 = Feather, add_size_param(1))
##   full rows: add_row(...)
##   Strength ▬▬● [2] [−][+]    Length ▬▬● [24] [−][+]   parameters, 2 per row: add_param(...)
##   (SUBGROUP_GAP) Crown                                a subsection among the parameters:
##   Height ▬▬● [0] [−][+]                               add_subsection("Crown"), then add_param
##   [✓] Rain ▬▬● [1.5]                                  override parameter: add_override_param
##                                                       (checkbox left of the name, override_mode)
##   ADVANCED (folds)                                     add_advanced(...), only with 3 or more
## Everything sits in ONE UIFxGrid: `label | track | value | − + slot`, the slot in every row
## (empty when the slider has no − +), so tracks and values line up; the panel calls
## UIFxBlock.align(blocks) so they also line up from block to block. − + come by themselves on
## whole-step sliders and on the one slider per block with the meta "nudge" (fine nudge).
## Advanced with 1 or 2 controls is no section: they join the grid (with an own mask: under
## Feather; without: after the parameters).
## A row that doesn't apply grays out IN PLACE (never moves); a row the block never has
## doesn't exist in it (has_switch / has_mask / has_eye). Mask = All grays the size rows.
## Data-agnostic: the panel wires the controls (switch, mask, shape, keep, width, height,
## reach, eye) to its values; the block only keeps the look and the rules above.
## The eye ("Show area") never saves and turns itself OFF when the block leaves the screen
## (it emits `eye.toggled(false)`), so the magenta area can't be forgotten on.

@export var has_switch := true:
	set(value):
		has_switch = value
		_sync_rows()
@export var has_mask := true:
	set(value):
		has_mask = value
		_sync_rows()
@export var has_eye := true:
	set(value):
		has_eye = value
		_sync_rows()
## The Mask row (All / Center / Edges) inside the own-mask rows. Off for a block that IS a mask
## (Cosmic Masks tab): shape, ratio and size only.
@export var has_mask_choice := true:
	set(value):
		has_mask_choice = value
		_sync_rows()

## Parameters per row: 2 (default) or 1 (a narrow block, e.g. the Wind panel's General).
@export_range(1, 2) var params_per_row := 2:
	set(value):
		params_per_row = value
		_sync_rows()

## While true (the HUD peeking with the right button) a block that leaves the screen keeps its
## eye on: the point of peeking is to look at the area.
static var keep_eyes := false

## Fewest controls for an Advanced section (fewer join the grid).
const ADVANCED_MIN := 3

## Row 1.
var switch: UIToggleSwitch
## Row 1, between the switch and the eye: colors, or the block's type switches (leaf types,
## Stepped edge). Hidden while empty.
var colors_box: HBoxContainer
var eye: UIIconToggle
## Own mask rows.
var mask: UIChoiceRow
var shape: UIChoiceRow
## Keep proportion: lock button right of the Width / Height pair (closed = Height follows Width).
var keep: UIIconToggle
var width: UISlider
var height: UISlider
var reach: UISlider
## Header of the folding Advanced section (only with ADVANCED_MIN controls or more).
var advanced: UIGroupTab
## Advanced open (unfolded).
var advanced_open := false:
	set(value):
		advanced_open = value
		_show_advanced()

## A list item's switch changed (add_item).
signal item_toggled(control: Control, on: bool)
## The X of a list item was pressed: the panel removes it (remove_item) if it agrees.
signal item_removed(control: Control)
## An override checkbox (add_override_param) was clicked.
signal override_toggled(control: Control, on: bool)

var _body: VBoxContainer
var _top: HBoxContainer
var _grid: UIFxGrid
var _divider: UIDivider
var _size0: Array = []  # [label, control] in the size section, column 1
var _size1: Array = []  # ... column 2
var _rows: Array[Control] = []  # full-width rows (add_row)
var _params: Array = []  # [label, control], or [subsection] (add_subsection: one full row)
var _items: Array = []  # [switch, control, remove button]: list items (add_item)
var _adv: Array = []  # [label, control]
var _labels := {}  # control -> its UILabel (grayed with it)
var _overrides := {}  # control -> its override CheckBox (add_override_param)
## Override mode (a Light / Heavy variant): the override checkboxes show, and a parameter whose
## box is off grays IN PLACE (it follows the base value); the boxes sit in front of their own
## names. Off: the boxes and their room go (every name at the left edge, under the subgroup
## titles), every parameter is editable.
## Parameters with a ☑ (add_toggle_param): control -> CheckBox.
var _toggles := {}
## Parameters with a ▶ in front of the name (add_play_param): control -> its button.
var _plays := {}
## A toggle parameter was turned on / off (its value is kept).
signal param_toggled(control: Control, on: bool)
var override_mode := false:
	set(value):
		override_mode = value
		_sync_overrides()
var _spacers: Array[Control] = []  # empty cells (rebuilt on every layout)
var _adv_spacers: Array[Control] = []
var _aligned := false  # widths set by UIFxBlock.align (the panel's): don't self-align
var _fw := -1  # field / track widths from align
var _tw := -1
var _name_col := UIPalette.LABEL_COLUMN  # The name column from align (LABEL_COLUMN alone).
var _group: Array = []  # the blocks align() lines this one up with


func _init() -> void:
	title = "Effect"
	padding = UIPalette.PAD_L
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	add_child(_body)

	_top = HBoxContainer.new()
	_top.add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	_body.add_child(_top)
	# The block is a SECTION (FRAME look): its "on" lives in the legend, before the title.
	look = UIGroupPanel.Look.FRAME
	switch = UIToggleSwitch.new()
	switch.text = ""
	switch.tooltip_text = "On / off"
	set_legend_switch(switch)
	colors_box = HBoxContainer.new()
	colors_box.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	_top.add_child(colors_box)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top.add_child(spacer)
	eye = UIIconToggle.new()
	eye.icons = [UIIcon.Icon.EYE]
	eye.state_names = ["Show area (magenta, for tests; never saved, off when the panel closes)"]
	eye.toggle_mode = true
	eye.small = true
	_top.add_child(eye)

	_grid = UIFxGrid.new()
	_body.add_child(_grid)
	mask = UIChoiceRow.new()
	mask.label = "Mask"
	mask.options = PackedStringArray(["All", "Center", "Edges"])
	mask.tooltip_text = "Where it acts: the whole screen, the center or the edges"
	mask.choice_selected.connect(func(_i: int) -> void: _sync_rules())
	shape = UIChoiceRow.new()
	shape.label = "Shape"
	shape.options = PackedStringArray(["Circle", "Rect"])
	# Width / Height: no track (field + − +: pixel precision); the free track room holds the lock.
	width = _slider(0.0, 2.0, 0.01)
	height = _slider(0.0, 2.0, 0.01)
	width.show_track = false
	height.show_track = false
	reach = _slider(0.0, 1.0, 0.01)
	width.value_changed.connect(func(_v: float) -> void: _sync_rules())
	_size0.append(_pair("Width", width, "Mask width (1 = the screen)"))
	_size0.append(_pair("Height", height, "Mask height (follows Width while the lock is closed)"))
	_size1.append(_pair("Feather", reach, "How far in the effect fades from the mask's edge (1 = from the center)"))
	keep = UIIconToggle.new()
	keep.icons = [UIIcon.Icon.UNLOCK, UIIcon.Icon.LOCK]
	keep.state_names = ["Keep proportion: off (Height is free)", "Keep proportion: on (Height = Width; Circle: a perfect circle, Rect: the screen's shape)"]
	keep.small = true
	keep.follow_pressed = true
	keep.toggled.connect(func(_on: bool) -> void: _sync_rules())
	keep.set_meta(&"fx_overlay", [width, height])
	advanced = UIGroupTab.new()
	advanced.text = "Advanced"
	advanced.tooltip_text = "Fine-tuning (click to open / close)"
	advanced.mouse_filter = Control.MOUSE_FILTER_STOP
	advanced.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	advanced.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	advanced.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advanced_open = not advanced_open
			advanced.accept_event())
	_divider = UIDivider.new()
	_divider.horizontal = true
	_sync_rows()


func _ready() -> void:
	_sync_overrides.call_deferred()  # The boxes' room, once the theme reached them.
	_sync_names.call_deferred()  # Same for the ☑ column (names line up).
	super._ready()
	visibility_changed.connect(_eye_off_when_hidden)
	if not Engine.is_editor_hint():
		get_viewport().gui_focus_changed.connect(_on_focus_changed)  # A cut name shows whole on focus.
	_sync_rows()
	if not _group.is_empty():
		_align_group.call_deferred()


## An ITEM of a list the user builds (e.g. the presets of an FX Comp): ONE per row, above the
## parameters:  [switch + name] [control: slider + value] [X]. The switch turns the item off
## without losing its value (the control grays in place); the X (in the − + slot) asks to take
## it out. The panel owns the data: listen to `item_toggled` / `item_removed` and call
## remove_item() when it agrees. Returns the item's switch.
func add_item(text: String, control: Control, on := true, tip := "") -> UIToggleSwitch:
	var sw := UIToggleSwitch.new()
	sw.text = text
	sw.button_pressed = on
	sw.tooltip_text = tip
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.set_meta(&"label", text)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if tip != "" and control.tooltip_text == "":
		control.tooltip_text = tip
	var x := UIIconToggle.new()
	x.icons = [UIIcon.Icon.CLOSE]
	x.state_names = ["Remove"]
	x.variant = UITextButton.Variant.GHOST
	x.small = true
	x.set_meta(&"fx_overlay", [control, control])
	sw.toggled.connect(func(pressed: bool) -> void:
		_set_enabled(control, pressed and item_state(control) == ItemState.NORMAL)
		item_toggled.emit(control, pressed))
	x.pressed.connect(func() -> void: item_removed.emit(control))
	_items.append([sw, control, x])
	_set_enabled(control, on)
	_sync_rows()
	return sw


## Takes an item out (its switch, control and X are freed).
func remove_item(control: Control) -> void:
	for it: Array in _items:
		if it[1] == control:
			_items.erase(it)
			for c: Control in it:
				if c.get_parent():
					c.get_parent().remove_child(c)
				c.queue_free()
			break
	_sync_rows()


## State of a list item (FX Comp B2, planos/fx-comp.md):
##   NORMAL = as added; MISSING = what it points at is gone (name grayed + "missing", switch and
##   control off, the X still takes it out); OVER_LIMIT = on, but past the most that can show at
##   once (name grayed, control grayed, `tip` says why; turning another item off frees a place).
enum ItemState { NORMAL, MISSING, OVER_LIMIT }
const MISSING_SUFFIX := " (missing)"


## Puts an item (by its control) in `state`. `tip` replaces the item's tooltips while not NORMAL.
func set_item_state(control: Control, state: ItemState, tip := "") -> void:
	for it: Array in _items:
		if it[1] != control:
			continue
		var sw: UIToggleSwitch = it[0]
		var name: String = control.get_meta(&"label", sw.text)
		sw.text = name + MISSING_SUFFIX if state == ItemState.MISSING else name
		sw.disabled = state == ItemState.MISSING
		for key: StringName in [&"font_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color"]:
			if state == ItemState.NORMAL:
				sw.remove_theme_color_override(key)
			else:
				sw.add_theme_color_override(key, UIPalette.TEXT_DISABLED)
		if not sw.has_meta(&"tip"):
			sw.set_meta(&"tip", sw.tooltip_text)
			control.set_meta(&"tip", control.tooltip_text)
		sw.tooltip_text = sw.get_meta(&"tip") if state == ItemState.NORMAL or tip == "" else tip
		control.tooltip_text = control.get_meta(&"tip") if state == ItemState.NORMAL or tip == "" else tip
		_set_enabled(control, state == ItemState.NORMAL and sw.button_pressed)
		control.set_meta(&"item_state", state)
		return


## An item's state (NORMAL when not an item).
func item_state(control: Control) -> ItemState:
	return control.get_meta(&"item_state", ItemState.NORMAL)


## The items' controls, in order.
func item_controls() -> Array:
	return _items.map(func(it: Array) -> Control: return it[1])


## A parameter of the effect (2 per row, in call order).
func add_param(text: String, control: Control, tip := "") -> Control:
	_params.append(_pair(text, control, tip))
	_sync_rows()
	return control

## An empty parameter slot (2 per row: it closes a row with one parameter, so a pair keeps its
## column and a colour never shares a row with a slider; "Layout de painel", parameter order).
func add_empty() -> void:
	_params.append([])
	_sync_rows()



## A parameter that a variant may override (e.g. Light / Heavy of a weather): like add_param, with
## a CheckBox (the DS "Marcar") LEFT of its name, in a slot that closes while the box hides (the
## names then start at the left edge; see _sync_names).
## In override_mode: on = this variant's own value (editable), off = the base value (grayed in
## place). The panel owns the data: set the box with set_override(control, on) and listen to
## override_toggled. Returns the checkbox.
func add_override_param(text: String, control: Control, tip := "") -> CheckBox:
	var pair := _pair(text, control, tip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slot := Control.new()  # The box's room; closes while it hides (normal tab).
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := CheckBox.new()
	box.focus_mode = Control.FOCUS_NONE
	box.tooltip_text = "Override: on = own value for this variant, off = same as Normal"
	slot.add_child(box)
	# The box centred on the name's height: it never makes its row taller than a plain one.
	slot.resized.connect(func() -> void:
		box.size = box.get_combined_minimum_size()
		box.position = Vector2(0, floorf((slot.size.y - box.size.y) / 2.0)))
	row.add_child(slot)
	var label := pair[0] as Control
	row.add_child(label)
	box.toggled.connect(func(on: bool) -> void:
		_sync_overrides()
		override_toggled.emit(control, on))
	_overrides[control] = box
	_params.append([row, control])
	_sync_rows()
	_sync_overrides()
	return box


## Sets an override box without its signal (the panel shows its data).
func set_override(control: Control, on: bool) -> void:
	var box: CheckBox = _overrides.get(control)
	if box and box.button_pressed != on:
		box.set_pressed_no_signal(on)
		_sync_overrides()


func _sync_overrides() -> void:
	for c: Control in _overrides:
		var box: CheckBox = _overrides[c]
		_set_enabled(c, not override_mode or box.button_pressed)
	_sync_names()


## A SUBGROUP ("Anatomia de painel", level 3): just its name in dim text (UISubtitle), no line
## and no box, as one full row among the parameters; the parameters added after it read as its
## group (e.g. Party Heads > "Crown"). Only with 3 or more controls under it. Starts a new row.
## More room ABOVE it than between rows (UIPalette.SUBGROUP_GAP, none when it is the grid's first
## row) and no divider: the space and the name already make the group.
func add_subsection(text: String) -> Control:
	var box := VBoxContainer.new()
	box.name = "Subsection"
	box.add_theme_constant_override(&"separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := Control.new()
	gap.name = "Gap"
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size.y = UIPalette.SUBGROUP_GAP - UIFxGrid.V_SEP
	box.add_child(gap)
	box.set_meta(&"fx_gap", gap)
	var title_label := UILabel.new()
	title_label.text = text
	title_label.theme_type_variation = &"UISubtitle"
	title_label.add_theme_color_override(&"font_color", UIPalette.TEXT_SOFT)  # Dim: the weakest level.
	box.add_child(title_label)
	box.set_meta(&"fx_full", true)
	_params.append([box])
	_sync_rows()
	return box


## A parameter of the own-mask size section, in column `column` (0: under Width / Height;
## 1: under Feather), e.g. the Cosmic masks' Position X / Y and Feather curve.
func add_size_param(text: String, control: Control, tip := "", column := 0) -> Control:
	(_size1 if column == 1 else _size0).append(_pair(text, control, tip))
	_sync_rows()
	return control


## A full-width parameter row (e.g. a UIChoiceRow "Pattern  [Stripes][Cross]"), above the
## parameters.
func add_row(control: Control) -> Control:
	control.set_meta(&"fx_full", true)
	_rows.append(control)
	_sync_rows()
	return control


## Shows / hides the rows again after the panel filled `colors_box` by hand.
func refresh_layout() -> void:
	_sync_rows()


## Applies the rules again (Mask = All grays the size rows, Keep locks Height) after the panel
## set the controls without signals.
func refresh() -> void:
	_sync_rules()


## A fine-tuning control (curves, keep growing...). With ADVANCED_MIN or more they fold under the
## "Advanced" header; with fewer they join the grid (see the class doc).
func add_advanced(text: String, control: Control, tip := "") -> Control:
	_adv.append(_pair(text, control, tip))
	_sync_rows()
	return control


## The Advanced section's controls (empty when there is none).
func advanced_controls() -> Array:
	return _adv.map(func(p: Array) -> Control: return p[1]) if _adv.size() >= ADVANCED_MIN else []


## A slider set up like every FX slider (typing past max is kept).
static func make_slider(lo: float, hi: float, step: float, greater := true) -> UISlider:
	var s := UISlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.allow_greater = greater
	return s


## Lines up every block of a panel: the same field width on every slider, the steppers' value
## under the sliders' fields, − + by the rule (whole step or "nudge"), and the same 4 column
## widths in every grid. Call once after building the panel (the blocks don't self-align then).
static func align(blocks: Array) -> void:
	# Widths come from the theme's font: blocks still out of the tree align again on ready.
	for b: UIFxBlock in blocks:
		b._group = blocks
	if blocks.any(func(b: UIFxBlock) -> bool: return not b.is_inside_tree()):
		return
	# The column TOKENS (UIPalette, "Anatomia de painel") are the floor: tracks and values sit on
	# the same x in every panel. Only a value that really needs more room widens its column.
	var fw := UIPalette.VALUE_COLUMN
	var tw := UIPalette.TRACK_COLUMN
	for b: UIFxBlock in blocks:
		for s in b._value_controls():
			if s is UISlider:
				fw = maxi(fw, (s as UISlider).needed_field_width())
				tw = maxi(tw, (s as UISlider).track_width)
	# The NAME column: LABEL_COLUMN is the minimum; it grows to the panel's longest name (up to
	# LABEL_COLUMN_MAX), the tracks giving up that room first (down to TRACK_COLUMN_MIN), so the
	# window keeps its width when it can. Past the cap the name is cut (whole in its tip / on focus).
	var name_w := UIPalette.LABEL_COLUMN
	for b: UIFxBlock in blocks:
		name_w = maxi(name_w, b._longest_name())
	name_w = mini(name_w, UIPalette.LABEL_COLUMN_MAX)
	var grow := name_w - UIPalette.LABEL_COLUMN
	var give := clampi(grow, 0, maxi(tw - UIPalette.TRACK_COLUMN_MIN, 0))
	tw -= give
	for b: UIFxBlock in blocks:
		b._aligned = true
		b._fw = fw
		b._tw = tw
		b._name_col = name_w
		b._fit_values(fw, tw)
		b._fit_names()
	# Control columns are the token (minus what the tracks gave), or wider when a control needs it.
	var ctl := UIPalette.CONTROL_COLUMN - give
	var cols := PackedInt32Array([name_w, ctl, name_w, ctl])
	for b: UIFxBlock in blocks:
		for i in [1, 3]:
			cols[i] = maxi(cols[i], b._grid.widest(i))
	# Choice rows: their buttons start where the tracks start (label column + grid gap).
	var choice_label := cols[0] + UIFxGrid.H_SEP - UIPalette.SPACE_M
	for b: UIFxBlock in blocks:
		b._grid.columns = cols
		# A dropdown parameter spans the whole control column (from where the tracks start to the
		# sliders' +): the arrow sits at the column's end and the picked text shows. Every panel.
		for d in b._dropdowns():
			d.custom_minimum_size.x = cols[1] if b.params_per_row < 2 else mini(cols[1], cols[3])  # Never widens a column.
		for row in b._choice_rows():
			row.label_width = choice_label
			var l := row.get("_label") as Label
			if l:
				UIFxBlock.fit_name(l, choice_label)


## align() again for the group once all its blocks are in the tree (built before the tree).
func _align_group() -> void:
	if _group.all(func(b: UIFxBlock) -> bool: return is_instance_valid(b) and b.is_inside_tree()):
		align(_group)


## Grays the WHOLE block in place (a block that can't be used here, e.g. its art is missing).
## The switch being off does NOT gray anything: the values stay editable.
func set_all_disabled(on: bool) -> void:
	switch.disabled = on
	eye.disabled = on
	mask.disabled = on
	keep.disabled = on
	for c in _labels:
		_set_enabled(c, not on)
	if not on:
		_sync_rules()


## True when the size rows are grayed (Mask = All).
func size_rows_disabled() -> bool:
	return has_mask and has_mask_choice and mask.selected == 0


func _sync_rows() -> void:
	if _body == null:
		return
	switch.visible = has_switch
	eye.visible = has_eye
	colors_box.visible = colors_box.get_child_count() > 0
	_top.visible = has_eye or colors_box.visible  # The switch is in the legend.
	_update_size()
	_relayout()
	if not _toggles.is_empty() or not _overrides.is_empty() or not _plays.is_empty():
		_sync_names()
	_sync_rules()


## Puts the grid's children back in row order (spacers fill the empty cells).
func _relayout() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		_grid.remove_child(c)
	for s in _spacers:
		s.free()
	_spacers.clear()
	_adv_spacers.clear()
	var section := _adv.size() >= ADVANCED_MIN
	var loose: Array = [] if section else _adv
	if has_mask:
		if has_mask_choice:
			_full(mask)
		_full(shape)
		var col1: Array = _size1 + loose
		for r in maxi(_size0.size(), col1.size()):
			_cells(_size0[r] if r < _size0.size() else [])
			_cells(col1[r] if r < col1.size() else [])
		_grid.add_child(keep)
	var params: Array = _params + ([] if has_mask else loose)
	# The divider separates the own-mask rows (Mask, Shape, size) from what follows; with no mask
	# rows it would be the grid's FIRST line ("Anatomia de painel": never first). The colors / eye
	# row above the grid is no kind of control to split from the numbers.
	if (not _rows.is_empty() or not params.is_empty() or not _items.is_empty()) and has_mask:
		_full(_divider)
	for r in _rows:
		_full(r)
	# Item switches share one width: the switches line up in a column whatever the names.
	var name_w := 0.0
	for it: Array in _items:
		(it[0] as Control).custom_minimum_size.x = 0
		name_w = maxf(name_w, (it[0] as Control).get_combined_minimum_size().x)
	for it: Array in _items:
		(it[0] as Control).custom_minimum_size.x = name_w
		_cells([it[0], it[1]])
		_cells([])
		_grid.add_child(it[2])
	var odd := false  # 2 per row: a parameter waits for its row's second one
	for p in params:
		if p.size() == 1:  # Subsection: closes the open row, then one full row.
			if odd:
				_cells([])
			odd = false
			var gap := (p[0] as Control).get_meta(&"fx_gap", null) as Control
			if gap:
				gap.visible = _grid.get_child_count() > 0  # Never room above the first row.
			_grid.add_child(p[0])
			continue
		_cells(p)
		if params_per_row == 1:
			_cells([])
		else:
			odd = not odd
	if odd:
		_cells([])
	if section:
		_full(advanced)
		for p in _adv:
			_cells(p, advanced_open)
		if _adv.size() % 2 == 1:
			_cells([], advanced_open)
	_fit_values(_fw, _tw)
	_grid.queue_sort()
	_grid.update_minimum_size()


func _full(c: Control) -> void:
	if not c.has_meta(&"fx_full"):
		c.set_meta(&"fx_full", true)
	_grid.add_child(c)


## A label + control pair as 2 cells ([] = 2 empty cells).
func _cells(pair: Array, shown := true) -> void:
	if pair.is_empty():
		for i in 2:
			var s := Control.new()
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.set_meta(&"fx_spacer", true)
			s.visible = shown
			_spacers.append(s)
			if not shown:
				_adv_spacers.append(s)
			_grid.add_child(s)
		return
	for c: Control in pair:
		c.visible = shown
		_grid.add_child(c)


## The full-width choice rows this block shows (own mask rows + add_row ones).
func _choice_rows() -> Array[UIChoiceRow]:
	var out: Array[UIChoiceRow] = []
	var rows: Array = ([mask, shape] if has_mask else []) + _rows
	for r in rows:
		if r is UIChoiceRow:
			out.append(r)
	return out


## Sliders and steppers in the grid.
## The UIDropdown parameters of the block (align stretches them over the control column).
func _dropdowns() -> Array[UIDropdown]:
	var out: Array[UIDropdown] = []
	for p in (_size0 + _size1 if has_mask else []) + _items + _params + _adv:
		if p.size() > 1 and p[1] is UIDropdown:
			out.append(p[1])
	return out


func _value_controls() -> Array:
	var out := []
	for p in (_size0 + _size1 if has_mask else []) + _items + _params + _adv:
		if p.size() > 1 and (p[1] is UISlider or p[1] is UIStepper):
			out.append(p[1])
	return out


## − + on EVERY slider (one step of its own `step` per click), one field width, steppers under the
## fields. List items keep the slot for their X instead of − +. Width / Height have no track: the
## lock sits in that free room, next to their fields.
## fw / tw = -1: this block's own widest field / track (a block alone, e.g. in the DS scene).
func _fit_values(fw: int, tw: int) -> void:
	var ctls := _value_controls()
	if fw < 0:
		fw = 0
		tw = 0
		for s in ctls:
			if s is UISlider:
				fw = maxi(fw, (s as UISlider).needed_field_width())
				tw = maxi(tw, (s as UISlider).track_width)
	for s in ctls:
		if s is UISlider:
			var sl := s as UISlider
			sl.step_buttons = _wants_steps(sl) and not _is_item(sl)
			sl.reserve_steps = _is_item(sl)
			sl.field_width = fw
			sl.track_width = tw if tw > 0 else sl.track_width
		elif s is UIStepper:
			var st := s as UIStepper
			st.lead_width = tw + UISlider.GAP if tw > 0 else 0
			st.value_width = fw


## One of the list items' controls (its − + slot holds the X).
func _is_item(c: Control) -> bool:
	return _items.any(func(it: Array) -> bool: return it[1] == c)


## Every slider and stepper of a block has − + (the human, 2026-11-14: one rule, the slider's own
## step). List items are the exception (their X takes the slot): see _fit_values.
static func _wants_steps(c: Control) -> bool:
	return c is UISlider or c is UIStepper


## A step of whole numbers (1, 5...): those sliders get − + (planos/cosmic.md, 10, rule 2).
static func whole_step(step: float) -> bool:
	return step >= 1.0 and is_equal_approx(fmod(step, 1.0), 0.0)


## Mask = All grays the size rows; Keep on locks Height to Width.
func _sync_rules() -> void:
	if not has_mask:
		return
	var off := size_rows_disabled()
	shape.disabled = off
	var loose: Array = _adv if _adv.size() < ADVANCED_MIN else []
	for p in _size0 + _size1 + loose:
		if p[1] != height:
			_set_enabled(p[1], not off)
	keep.disabled = off
	var locked := keep.button_pressed
	keep.queue_redraw()  # Also when the panel set keep without its signal.
	_set_enabled(height, not off and not locked)
	if locked and not is_equal_approx(height.value, width.value):
		height.value = width.value  # Shows the same value (the data side does the real rule).


## Grays one of this block's controls in place (and its label), for rules the owner keeps
## (e.g. the Cosmic Lens: Globe grays Curvature). Never hides it.
func set_control_enabled(c: Control, on: bool) -> void:
	_set_enabled(c, on)


## Replaces the tooltip of one of this block's controls and of its label (e.g. a panel whose
## Width means something else than "1 = the screen").
func set_tip(c: Control, tip: String) -> void:
	c.tooltip_text = tip
	var l: UILabel = _labels.get(c)
	if l:
		l.tooltip_text = tip


## Width of the control column now (after align): a control that must span it, like a dropdown
## row ("Lista  Nome | [▾]"), takes this as its minimum width so its right edge meets the sliders'.
func control_column_width() -> int:
	return _grid.column_width(1)


func _set_enabled(c: Control, on: bool) -> void:
	if c is UISlider:
		(c as UISlider).editable = on
	elif c is UIStepper:
		(c as UIStepper).editable = on
	elif c is BaseButton:
		(c as BaseButton).disabled = not on
	elif c is UIChoiceRow:
		(c as UIChoiceRow).disabled = not on
	elif c is UIColorPicker:
		(c as UIColorPicker).editable = on
	c.set_meta(&"fx_enabled", on)
	_paint_name(c)


## Marks a control's row as "changed from the official / factory value" (rule 52 layers: the
## Routine panel's override over the .tres): the name in TEXT_CHANGED (blue), and the tooltips of
## the control and its name get `official` on a new line ("Official: esquina"). off = back to
## normal. Disabled wins (grey) while the row is off.
func set_changed(c: Control, on: bool, official := "") -> void:
	if not c.has_meta(&"fx_base_tip"):
		c.set_meta(&"fx_base_tip", c.tooltip_text)
	var base: String = c.get_meta(&"fx_base_tip")
	var tip := base + ("\n" if base != "" else "") + official if on and official != "" else base
	c.set_meta(&"fx_changed", on)
	c.tooltip_text = tip
	if c is UIChoiceRow:
		(c as UIChoiceRow).changed = on
	var l: UILabel = _labels.get(c)
	if l:
		l.tooltip_text = tip
	_paint_name(c)


## Whether set_changed marked this control.
func is_changed(c: Control) -> bool:
	return c.get_meta(&"fx_changed", false)


func _paint_name(c: Control) -> void:
	var l: UILabel = _labels.get(c)
	if l == null:
		return
	var color := UIPalette.TEXT
	if not c.get_meta(&"fx_enabled", true):
		color = UIPalette.TEXT_DISABLED
	elif c.get_meta(&"fx_changed", false):
		color = UIPalette.TEXT_CHANGED
	l.add_theme_color_override(&"font_color", color)


## Opens / folds the Advanced section: its rows show or hide (the grid skips hidden rows).
func _show_advanced() -> void:
	if _adv.size() < ADVANCED_MIN:
		return
	for p in _adv:
		for c: Control in p:
			c.visible = advanced_open
	for s in _adv_spacers:
		s.visible = advanced_open
	if _grid:
		_grid.queue_sort()
		_grid.update_minimum_size()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Parts this block never showed (no own mask, no Advanced...) are not in the tree: free them.
		var parts: Array = [mask, shape, keep, advanced, _divider] + _rows
		for p in _size0 + _size1 + _params + _adv:
			parts.append_array(p)
		for c in parts:
			if is_instance_valid(c) and (c as Node).get_parent() == null:
				(c as Node).free()


func _eye_off_when_hidden() -> void:
	if not is_visible_in_tree() and eye.button_pressed and not keep_eyes:
		eye.button_pressed = false  # Emits toggled(false): the panel hides the area.


func _slider(lo: float, hi: float, step: float) -> UISlider:
	return make_slider(lo, hi, step)


## [label, control]: the label (grays with the control) and the control, centered in its row.
## Room for a name: the label column, minus the box in front of it (toggle / override rows) or
## the empty room that lines plain names up with them (a block with toggles).
func _name_width(l: Label) -> int:
	return _name_col - (_check_room() if _has_box(l) else 0)


## The widest name of this block as drawn (text + its padding / ☑ room), for align().
func _longest_name() -> int:
	var w := 0
	for c: Control in _labels:
		var l: Label = _labels[c]
		var font := l.get_theme_font(&"font")
		if font == null or l.text.is_empty():
			continue
		var pad := l.get_theme_stylebox(&"normal")
		var text_w := ceili(font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size(&"font_size")).x)
		w = maxi(w, text_w + (int(pad.content_margin_left + pad.content_margin_right) if pad else 0) + (_check_room() if _has_box(l) else 0))
	return w


## Every name fitted to the column again (after align moved it).
func _fit_names() -> void:
	for c: Control in _labels:
		var l: Label = _labels[c]
		if l.is_inside_tree():
			fit_name(l, _name_width(l))


## Room in front of a PLAIN name: the ☑ + its gap when the block has toggle parameters (their
## boxes always show), else 0. Override boxes don't push the plain names: they only come and go
## with override_mode, in front of their own names.
func _box_room() -> int:
	return 0 if _toggles.is_empty() and _plays.is_empty() else _check_room()


## Does this name have a ☑ showing in front of it (a toggle, or an override in override_mode)?
func _has_box(l: Label) -> bool:
	for c: Control in _labels:
		if _labels[c] == l:
			return _toggles.has(c) or _plays.has(c) or (override_mode and _overrides.has(c))
	return false


## Width of a ☑ + its gap.
func _check_room() -> int:
	for d: Dictionary in [_toggles, _overrides, _plays]:
		for c in d:
			var box := d[c] as Control
			if box.is_inside_tree():
				return ceili(box.get_combined_minimum_size().x) + UIPalette.SPACE_M
	return 0


## A parameter that can be turned OFF WITHOUT LOSING ITS VALUE ("Anatomia de painel", part 1 of
## the line): ☑ in front of the name; off = the control grays in place. The names of the other
## parameters of the block move in by the same room, so all names line up. Returns the box.
func add_toggle_param(text: String, control: Control, tip := "", on := true) -> CheckBox:
	var box := add_override_param(text, control, tip)
	box.tooltip_text = "On: this parameter acts. Off: it doesn't (its value is kept)"
	box.set_pressed_no_signal(on)
	_toggles[control] = box
	_overrides.erase(control)
	box.toggled.connect(func(v: bool) -> void:
		_set_enabled(control, v)
		param_toggled.emit(control, v))
	_set_enabled(control, on)
	_sync_names()
	return box


## A parameter of a LIST OF SOUNDS (DS, "Ferramenta e debug": in a list of sounds, the play is on
## the row): a mini ▶ (UIMiniIconButton, the size of one − / +) in the ☑ column, in front of the
## name; one click plays that sound only, at its current values (the panel listens to `pressed`
## and swaps the icon to PAUSE while it plays). The other names of the block move in by the
## same room (like add_toggle_param), so all names line up. Returns the button.
func add_play_param(text: String, control: Control, tip := "", play_tip := "") -> UIMiniIconButton:
	var pair := _pair(text, control, tip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var button := UIMiniIconButton.new()  # The size of one − / +: rows stay as close as plain ones.
	button.icon = UIIcon.Icon.PLAY
	button.tooltip_text = play_tip if play_tip != "" else "Play %s" % text
	slot.add_child(button)
	# Centred on the name's height: it never makes its row taller than a plain one.
	slot.resized.connect(func() -> void:
		button.size = button.get_combined_minimum_size()
		button.position = Vector2(0, floorf((slot.size.y - button.size.y) / 2.0)))
	row.add_child(slot)
	row.add_child(pair[0] as Control)
	_plays[control] = button
	_params.append([row, control])
	_sync_rows()
	_sync_names()
	return button


## The ▶ of a play parameter (null = it has none).
func play_of(control: Control) -> UIMiniIconButton:
	return _plays.get(control)


## The ☑ of a toggle parameter (null = it has none).
func toggle_of(control: Control) -> CheckBox:
	return _toggles.get(control)


## The ☑ column ("Anatomia da linha", part 1): toggle boxes always show (and the plain names get
## the same room in front, so all names line up); override boxes only in override_mode. A hidden
## box's slot closes, so with none showing (e.g. a weather's Normal tab) every name starts at the
## left edge, under the subgroup titles (no empty room there).
func _sync_names() -> void:
	var room := _box_room()
	for d: Dictionary in [_toggles, _overrides]:
		for c: Control in d:
			var box: CheckBox = d[c]
			var shown := d == _toggles or override_mode
			box.visible = shown
			var slot := box.get_parent() as Control
			if slot and box.is_inside_tree():
				slot.custom_minimum_size.x = box.get_combined_minimum_size().x if shown else 0.0
				slot.visible = shown  # A hidden slot takes no gap in its row either.
	for c: Control in _plays:
		var b: Control = _plays[c]
		if b.is_inside_tree():
			(b.get_parent() as Control).custom_minimum_size.x = b.get_combined_minimum_size().x
	for c: Control in _labels:
		var l: Label = _labels[c]
		var in_row := _toggles.has(c) or _plays.has(c) or (override_mode and _overrides.has(c))
		if room == 0:
			l.remove_theme_stylebox_override(&"normal")  # No ☑ column: the theme's look.
		else:
			var pad := StyleBoxEmpty.new()
			pad.content_margin_left = 0 if in_row or _overrides.has(c) else room
			l.add_theme_stylebox_override(&"normal", pad)
		if l.is_inside_tree():
			fit_name(l, _name_col - (_check_room() if in_row else 0))


## A NAME in its fixed column ("Anatomia de painel": the column never grows for a name): exactly
## `width` px, cut with "…" when it doesn't fit, and then the whole name leads its tooltip.
static func fit_name(l: Label, width: int) -> void:
	l.custom_minimum_size.x = width
	# Trim, never clip: the UI fonts' line box is cut at the capitals (UIFonts), so clip_text would
	# also cut the legs of y, p, g, ç below them ("Layer" read "Laver"). The trim keeps the width.
	l.clip_text = false
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var font := l.get_theme_font(&"font")
	if font and not font.has_char(0x2026):
		l.ellipsis_char = "."  # The pixel font has no "…": a dot reads the same at this size.
	var tip: String = l.get_meta(&"own_tip", l.tooltip_text)
	l.set_meta(&"own_tip", tip)
	var pad := l.get_theme_stylebox(&"normal")
	var room := width - (int(pad.content_margin_left) if pad else 0)
	var cut := font != null and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			l.get_theme_font_size(&"font_size")).x > room
	l.tooltip_text = (l.text + (": " + tip if tip != "" else "")) if cut else tip
	l.set_meta(&"cut", cut)  # Cut: the whole name shows on keyboard / gamepad focus too (name tag).


# --- Whole name on focus (a cut name, keys / gamepad: no mouse hover to show its tip) ---

var _name_tag: PanelContainer


## The focused control's row name, shown whole in a tag over the name while it is cut.
func _on_focus_changed(c: Control) -> void:
	var label: Label = null
	if c and is_ancestor_of(c):
		for row: Control in _labels:
			if row == c or row.is_ancestor_of(c):
				label = _labels[row]
				break
	if label == null or not label.get_meta(&"cut", false) or not label.is_visible_in_tree():
		if _name_tag:
			_name_tag.hide()
		return
	if _name_tag == null:
		_name_tag = PanelContainer.new()
		_name_tag.name = "NameTag"
		_name_tag.theme_type_variation = &"TooltipPanel"
		_name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name_tag.top_level = true
		_name_tag.z_index = 10
		_name_tag.add_child(Label.new())
		add_child(_name_tag, false, Node.INTERNAL_MODE_BACK)
	(_name_tag.get_child(0) as Label).text = label.text
	_name_tag.show()
	_name_tag.reset_size()
	# Over the name, its left edge on the name's; kept on screen.
	var r := label.get_global_rect()
	var at := Vector2(r.position.x, r.position.y - _name_tag.size.y - UIPalette.SPACE_S)
	var view := get_viewport_rect().size
	at.x = clampf(at.x, 0.0, view.x - _name_tag.size.x)
	if at.y < 0.0:
		at.y = r.end.y + UIPalette.SPACE_S
	_name_tag.global_position = at.floor()


## The name tag shown now (null / hidden = none): for tests.
func name_tag_text() -> String:
	return (_name_tag.get_child(0) as Label).text if _name_tag and _name_tag.visible else ""


func _pair(text: String, control: Control, tip: String) -> Array:
	if text != "":
		control.set_meta(&"label", text)  # Name in the peek tag (UIValueTag).
	var l := UILabel.new()
	l.text = text
	l.tooltip_text = tip
	_labels[control] = l
	l.ready.connect(func() -> void: fit_name(l, _name_width(l)), CONNECT_ONE_SHOT)
	if tip != "" and control.tooltip_text == "":
		control.tooltip_text = tip
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return [l, control]
