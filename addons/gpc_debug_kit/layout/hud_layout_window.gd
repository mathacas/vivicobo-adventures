class_name HudLayoutWindow
extends VBoxContainer
## The kit's "HUD Layout" window content (rule 67): every HUD piece with a LayoutTunable shows up by
## itself, no panel written for it.
##   top row   Default / Revert / Save = DebugKit.layout's SavedSettings (stored
##             pieces; debug_saved() for the kit's host).
##   Pieces    the tree (parent_id): one exclusive button per piece, children indented.
##   Layout    Anchor (UIAnchorPicker), X, Y (UIStepper − +), Padding: Left, Right, Top, Bottom.
##             Only the fields the piece has; whole px. ▶ Preview (piece with layout_preview):
##             shows it as in the game; one at a time, off when the piece changes or the window closes.
## Never cites the game: only the kit and the DS.

## Stepper id -> [label, min, max, tooltip]; "x" / "y" = the axes of anchor_offset.
const STEPPERS := {
	"x": ["X", -640, 640, "From the anchor point, sideways (px; negative = left)"],
	"y": ["Y", -360, 360, "From the anchor point, down (px; negative = up)"],
	"pad_left": ["Left", 0, 64, "Room inside the piece, left (px)"],
	"pad_right": ["Right", 0, 64, "Room inside the piece, right (px)"],
	"pad_top": ["Top", 0, 64, "Room inside the piece, top (px)"],
	"pad_bottom": ["Bottom", 0, 64, "Room inside the piece, bottom (px)"],
}
## Indent of a child piece in the tree (base px), per level.
const INDENT := 8
## Width of each stepper's value box (fits "-640").
const VALUE_W := 22

## Where the pieces are (DebugKit.layout, found on ready; a test may set it before).
var store: HudLayoutStore
## The kit's guides (they draw the piece's box).
var guides: DebugGuides
var top: UIFxPanelTop
var tree_block: UIFxBlock
var layout_block: UIFxBlock
var tree_box: VBoxContainer
var anchor_pick: UIAnchorPicker
## "Respect safe zone" of the selected piece (hidden for a piece without the option).
var safe_switch: UIToggleSwitch
const TIP_SAFE := "Keep the piece inside the screen's safe zone (HUD > Comp > Screen margin)"
## Where the Debug Panel's windows open (its `open_near_anchor`, LayoutTunable.BOOL_FIELDS).
var near_switch: UIToggleSwitch
const TIP_NEAR := "On: a window opens against the Debug Panel, on its anchor's side, growing toward the center. Off: in the middle of the screen"
var steppers := {}  # id -> UIStepper
var selected: StringName
var _tree_buttons := {}  # id -> UITextButton
## "▶ Preview" of the selected piece (only for a piece with layout_preview; off by default).
var preview_button: UIIconToggle
## The Anchor row: the picker and the preview button.
var anchor_row: HBoxContainer
const TIP_PREVIEW := "Preview: show the piece as it looks in the game, to place it (never saved)"
const TIP_PREVIEW_ON := "Stop the preview"
var _group := ButtonGroup.new()
var _syncing := false


func _init() -> void:
	name = "HudLayout"
	add_theme_constant_override(&"separation", UIPalette.SPACE_XL)


func _ready() -> void:
	var kit := get_node_or_null(^"/root/DebugKit")
	if store == null and kit:
		store = kit.get(&"layout") as HudLayoutStore
	if guides == null and kit:
		guides = kit.get(&"guides") as DebugGuides
	top = UIFxPanelTop.new()
	top.master_text = ""
	add_child(top)
	top.refresh()
	if store:
		store.settings.bind(top.save_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UIPalette.SPACE_XXL)
	add_child(row)
	tree_block = _block(row, "Pieces")
	if UISkin.flat:  # A skin's frameless sections: a thin line keeps the list apart from its fields.
		var line := UIDivider.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
	tree_box = VBoxContainer.new()
	tree_box.add_theme_constant_override(&"separation", UIPalette.SPACE_S)
	tree_block.add_row(tree_box)
	layout_block = _block(row, "Layout")
	anchor_pick = UIAnchorPicker.new()
	anchor_pick.set_tip("The piece's point that sits on its parent's same point (then X / Y)")
	anchor_pick.point_selected.connect(_on_anchor_picked)
	# Anchor and the ▶ preview share one row (the preview button only shows for a piece that has it).
	anchor_row = HBoxContainer.new()
	anchor_row.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	anchor_row.add_child(anchor_pick)
	preview_button = UIIconToggle.new()
	preview_button.icons = [UIIcon.Icon.PLAY, UIIcon.Icon.STOP]
	preview_button.state_names = [TIP_PREVIEW, TIP_PREVIEW_ON]
	preview_button.follow_pressed = true
	preview_button.small = true
	preview_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview_button.toggled.connect(_on_preview_toggled)
	anchor_row.add_child(preview_button)
	if UISkin.flat:
		# A skin: ▶ as wide as the − + chips under it, so it sits right over the + (same column).
		var chip := UISkin.skin_size("step_button")
		if chip.x > 0:
			preview_button.custom_minimum_size = Vector2(chip.x, maxf(chip.y, preview_button.custom_minimum_size.y))
			preview_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	layout_block.add_param("Anchor", anchor_row, "The piece's point that sits on its parent's same point (then X / Y)")
	safe_switch = UIToggleSwitch.new()
	safe_switch.text = "Respect safe zone"
	safe_switch.tooltip_text = TIP_SAFE
	safe_switch.toggled.connect(func(on: bool) -> void: _write({LayoutTunable.RESPECT_SAFE: on}))
	layout_block.add_row(safe_switch)
	near_switch = UIToggleSwitch.new()
	near_switch.text = "Open windows near it"
	near_switch.tooltip_text = TIP_NEAR
	near_switch.toggled.connect(func(on: bool) -> void: _write({"open_near_anchor": on}))
	layout_block.add_row(near_switch)
	_stepper("x")
	_stepper("y")
	layout_block.add_subsection("Padding")
	for id in ["pad_left", "pad_right", "pad_top", "pad_bottom"]:
		_stepper(id)
	UIFxBlock.align([layout_block])
	if store:
		store.pieces_changed.connect(_build_tree)
	visibility_changed.connect(_on_visibility_changed)
	_build_tree()


func _exit_tree() -> void:
	if store:
		store.stop_previews()


## Closing the window stops the preview; opening it refreshes the fields.
func _on_visibility_changed() -> void:
	if not is_visible_in_tree() and store:
		store.stop_previews()
	_sync()


func _on_preview_toggled(on: bool) -> void:
	if _syncing:
		return
	var t := _piece()
	if t:
		t.set_preview(on)


## The kit's host binds Default / Revert / Save here (rule 66).
func debug_saved() -> SavedSettings:
	return store.settings if store else null


## Selects piece `id` (the tree button, the fields).
func select(id: StringName) -> void:
	if id != selected and store:
		store.stop_previews()  # Another piece: the old one's preview goes.
	selected = id
	if store:  # The guides (when on) show the selected piece only.
		for p: LayoutTunable in store.pieces():
			p.guides_on = p.id == id
	if guides:
		guides.queue_redraw()
	if _tree_buttons.has(id):
		(_tree_buttons[id] as BaseButton).set_pressed_no_signal(true)
	_sync()


## Sets a field like the user would (tests): "anchor_point", "x", "y" or a pad_*.
func set_field(id: String, v: int) -> void:
	if id == "anchor_point":
		anchor_pick.point_selected.emit(v)
	elif steppers.has(id):
		(steppers[id] as UIStepper).value = v


func _block(row: HBoxContainer, title: String) -> UIFxBlock:
	var blk := UIFxBlock.new()
	blk.title = title
	blk.has_switch = false
	blk.has_eye = false
	blk.has_mask = false
	blk.params_per_row = 1
	var column := VBoxContainer.new()
	column.add_child(blk)
	row.add_child(column)
	return blk


func _stepper(id: String) -> void:
	var spec: Array = STEPPERS[id]
	var st := UIStepper.new()
	st.min_value = spec[1]
	st.max_value = spec[2]
	st.step = 1
	st.decimals = 0
	st.format = "{v}"
	st.value_width = VALUE_W
	# X / Y reach the whole screen of THIS project (its base size), not a fixed 640x360.
	var axis := {"x": "display/window/size/viewport_width", "y": "display/window/size/viewport_height"}
	if axis.has(id):
		var reach := int(ProjectSettings.get_setting(axis[id], spec[2]))
		st.min_value = -reach
		st.max_value = reach
		if reach >= 1000:
			st.value_width = VALUE_W + 6  # Room for "-1920".
	st.tooltip_text = spec[3]
	st.value_changed.connect(func(v: float) -> void:
		if id == "x" or id == "y":
			var t := _piece()
			if t == null:
				return
			var cur: Vector2i = t.read().get("anchor_offset", Vector2i.ZERO)
			_write({"anchor_offset": Vector2i(roundi(v), cur.y) if id == "x" else Vector2i(cur.x, roundi(v))})
		else:
			_write({id: roundi(v)}))
	layout_block.add_param(spec[0], st, spec[3])
	steppers[id] = st


func _piece() -> LayoutTunable:
	return store.piece(selected) if store and selected != &"" else null


## A new anchor from the picker: X / Y go back to 0, so the piece sits right on the new corner
## instead of leaving the screen with the old offset (Revert / Default still bring the saved one).
func _on_anchor_picked(i: int) -> void:
	var t := _piece()
	if t == null:
		return
	var d := {"anchor_point": i}
	if int(t.read().get("anchor_point", i)) != i:
		d["anchor_offset"] = Vector2i.ZERO
	_write(d)
	_sync()


func _write(d: Dictionary) -> void:
	if _syncing:
		return
	var t := _piece()
	if t == null:
		return
	t.write(d)
	if store:
		store.touched()
	if guides:
		guides.refresh()


## The tree again (a piece came or left): roots first, each with its children indented under it.
func _build_tree() -> void:
	for c in tree_box.get_children():
		c.queue_free()
	_tree_buttons.clear()
	var list: Array[LayoutTunable] = store.pieces() if store else []
	var ids := list.map(func(t: LayoutTunable) -> StringName: return t.id)
	for t: LayoutTunable in list:
		if t.parent_id == &"" or not ids.has(t.parent_id):
			_tree_add(t, list, 0)
	if (selected == &"" or not ids.has(selected)) and not list.is_empty():
		selected = list[0].id
	select(selected)


func _tree_add(t: LayoutTunable, list: Array[LayoutTunable], depth: int) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 0)
	var gap := Control.new()
	gap.custom_minimum_size.x = INDENT * depth
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(gap)
	var b := UITextButton.new()
	b.text = t.title if t.title != "" else String(t.id)
	b.toggle_mode = true
	b.button_group = _group
	b.tooltip_text = "%s (%s)" % [b.text, t.id]
	b.pressed.connect(select.bind(t.id))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(b)
	tree_box.add_child(line)
	_tree_buttons[t.id] = b
	for child: LayoutTunable in list:
		if child.parent_id == t.id:
			_tree_add(child, list, depth + 1)


## The fields from the selected piece (no signal back); a field the piece lacks is grayed.
func _sync() -> void:
	var t := _piece()
	layout_block.title = t.title if t and t.title != "" else "Layout"
	var values := t.read() if t else {}
	_syncing = true
	layout_block.set_control_enabled(anchor_row, values.has("anchor_point"))
	anchor_pick.disabled = not values.has("anchor_point")
	if values.has("anchor_point"):
		anchor_pick.point = int(values["anchor_point"])
	var off: Vector2i = values.get("anchor_offset", Vector2i.ZERO)
	var nums := {"x": off.x, "y": off.y}
	for id: String in ["pad_left", "pad_right", "pad_top", "pad_bottom"]:
		nums[id] = int(values.get(id, 0))
	for id: String in steppers:
		var st: UIStepper = steppers[id]
		var has := values.has("anchor_offset") if id == "x" or id == "y" else values.has(id)
		st.value = nums[id]
		layout_block.set_control_enabled(st, has)
	safe_switch.visible = t != null and t.has_safe_option()
	safe_switch.set_pressed_no_signal(t != null and t.respect_safe)
	near_switch.visible = values.has("open_near_anchor")  # Only a piece with the field (the Debug Panel).
	near_switch.set_pressed_no_signal(bool(values.get("open_near_anchor", true)))
	preview_button.visible = t != null and t.has_preview()
	preview_button.set_pressed_no_signal(t != null and t.preview_on)
	preview_button.set_state(1 if preview_button.button_pressed else 0, false)  # The icon follows (no signal).
	_syncing = false
