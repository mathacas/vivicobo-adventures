@tool
class_name UIFxPanelTop
extends HBoxContainer
## Top row of EVERY FX panel (inside a window its save corner and master move to the window's
## Header and this row keeps only the TABS + extras, or disappears; "Anatomia de painel"):
##   [● Master] master_extras │ [Tab][Tab][Tab] │ extras ...    [preset bar or Default][Revert][Save]
## Master switch on the left (hidden when `master_text` is ""), tabs in the middle (a label-less
## UIChoiceRow; hidden without `tabs`), `extras` for the tab's own switches (CRT: On, Same as
## Game), and the save corner on the right: a UIPresetBar (presets_enabled off = a UISaveBar: [Default][Revert][Save], `save_bar`).
## Data-agnostic: the panel wires master / tabs / presets to its values.

@export var master_text := "On":
	set(value):
		master_text = value
		_sync()
## Keeps the master's room while `master_text` is "" (tabs where one effect has no On, e.g. the
## Flash): an EMPTY slot, no fake switch, so the tabs never move when you switch tabs.
@export var keep_master_slot := false:
	set(value):
		keep_master_slot = value
		_sync()
## The master's text the reserved slot is measured with.
const SLOT_TEXT := "On"

@export var tabs := PackedStringArray():
	set(value):
		tabs = value
		if tab_row:
			tab_row.options = value
		_sync()

var master: UIToggleSwitch
## Right next to the master (e.g. the Cosmic's Intensity), before the tabs. Hidden while empty.
var master_extras: HBoxContainer
var tab_row: UIChoiceRow
## The tab's own controls, after the tabs (hidden while empty).
var extras: HBoxContainer
var presets: UIPresetBar
## Hand the save corner (and the master, when this is the window's content) to the window's
## Header (UIWindowHeader) when inside a UIFloatPanel. Off = keep them in this row.
@export var save_in_header := true
var _window: UIFloatPanel
var _master_in_header := false
## The save corner of a panel without presets (= presets.save_bar): SavedSettings.bind(save_bar).
var save_bar: UISaveBar

var _master_slot: Control  # Empty room the size of the master (keep_master_slot).
var _div_master: UIDivider
var _div_tabs: UIDivider


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	master = UIToggleSwitch.new()
	add_child(master)
	_master_slot = Control.new()
	_master_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_master_slot)
	master_extras = HBoxContainer.new()
	master_extras.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	add_child(master_extras)
	_div_master = _divider()
	add_child(_div_master)
	tab_row = UIChoiceRow.new()
	tab_row.label = ""
	tab_row.options = tabs
	add_child(tab_row)
	_div_tabs = _divider()
	add_child(_div_tabs)
	extras = HBoxContainer.new()
	extras.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	add_child(extras)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size.x = UIPalette.SPACE_XXL
	add_child(spacer)
	presets = UIPresetBar.new()
	presets.presets_enabled = false
	add_child(presets)
	save_bar = presets.save_bar
	_sync()


func _ready() -> void:
	_sync()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and not Engine.is_editor_hint() and save_in_header and _window == null:
		_hand_over.call_deferred()


## Inside a window (UIFloatPanel): the save corner goes to the window's HEADER, and so does the
## master switch when this panel IS the window's content (not a group inside it). Same objects:
## `presets`, `save_bar` and `master` keep working for the panel. A row left with nothing in it
## takes no room ("Anatomia de painel": no line just to hold a button).
func _hand_over() -> void:
	if not is_inside_tree() or _window != null:
		return
	var direct := true
	var n := get_parent()
	while n and not n is UIFloatPanel:
		if n is UIGroupPanel:
			direct = false
		n = n.get_parent()
	if n == null:
		return
	_window = n as UIFloatPanel
	_window.header.add_action(presets)
	if direct:
		_window.header.set_master(master)
		_window.header.set_master(master_extras)
		_master_in_header = true
	# The moved parts show while this panel shows (they no longer sit inside it).
	var holder := get_parent() as CanvasItem
	holder.visibility_changed.connect(_follow.bind(holder))
	_follow(holder)
	_sync()


func _follow(holder: CanvasItem) -> void:
	presets.visible = holder.is_visible_in_tree()
	if _master_in_header:
		_sync()


## Shows / hides the parts and their dividers (call after filling `extras`).
func _sync() -> void:
	if master == null:
		return
	var empty_slot := master_text == "" and keep_master_slot
	if empty_slot:
		master.text = SLOT_TEXT  # Measured with the text it has on the other tabs.
		_master_slot.custom_minimum_size = Vector2(master.get_combined_minimum_size().x, 0)
	master.text = master_text
	var holder_on := _window == null or (get_parent() as CanvasItem).is_visible_in_tree()
	master.visible = master_text != "" and holder_on
	_master_slot.visible = empty_slot and not _master_in_header
	master_extras.visible = master_extras.get_child_count() > 0 and holder_on
	tab_row.visible = not tabs.is_empty()
	extras.visible = extras.get_child_count() > 0
	var master_here := not _master_in_header and (master.visible or _master_slot.visible or master_extras.visible)
	_div_master.visible = master_here and (tab_row.visible or extras.visible)
	_div_tabs.visible = tab_row.visible and extras.visible
	if _window:
		visible = master_here or tab_row.visible or extras.visible


func refresh() -> void:
	_sync()


func _divider() -> UIDivider:
	var d := UIDivider.new()
	d.custom_minimum_size = Vector2(1, 12)
	return d
