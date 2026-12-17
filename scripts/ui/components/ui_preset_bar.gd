@tool
class_name UIPresetBar
extends HBoxContainer
## Preset bar of the FX panels (top right corner):  [Black hole* ▾] [Revert] [Save●] [New] [Delete]
## Data-agnostic: it shows a list and asks; the panel does the reading / writing (FxPresets).
##   Dropdown: the presets, "Default" (the code defaults, built in) always first. A `*` after the
##     name = unsaved changes (`dirty`). Picking another preset DISCARDS them (debug tool; the
##     tooltip says so).
##   Revert: back to the preset's file (on Default: the code defaults). Disabled without `dirty`.
##   Save (hold 0.6 s, UIHoldConfirm): writes the current one over itself. Disabled on Default
##     ("use New") and without `dirty`. Feedback: show_result(err) = the "ok" on the button + the
##     tool snackbar ("Preset saved: <name>" / "Save failed").
##   New: the bar turns into  [ name____ ] [Create] [Cancel]. Empty, repeated or "default" name
##     = Create disabled + field invalid (the tooltip says why). Create adds it and selects it.
##   Delete (disabled on Default): LOCKED for DELETE_ARM s every time it shows up or another preset
##     is picked (countdown bar), then HOLD to delete (UIHoldConfirm style Delete: red fill, shake).
##     A tap says "Hold to delete". It never swaps the buttons nor changes the bar's width (an extra
##     question, if ever needed, goes in a UIModal over it). Deleted -> Default selected.
## `builtin` off (the HUD window: one place to save, the active preset IS the game's): no "Default"
##   entry; a [Default] button instead (`default_requested`: the factory values on the active preset,
##   not saved); Save writes any preset; Delete works while 2 or more are left and then selects the
##   first one left.
## `presets_enabled` off (panel without presets): a UISaveBar ([Default] [Revert] [Save●]) in the
## same corner, exposed as `save_bar` (SavedSettings.bind(save_bar)); its requests also come out
## of this bar's signals (old panels keep working).
## Until someone sets `dirty`, Save stays enabled and Revert disabled (panels not wired yet).

signal preset_selected(id: StringName)
signal save_requested(id: StringName)
signal create_requested(id: StringName, display_name: String)
signal delete_requested(id: StringName)
## Revert: back to the last saved values (the preset's file).
signal revert_requested
## Only with presets_enabled off: the save bar's [Default] (the factory values, not saved).
signal default_requested

enum Mode { NORMAL, NEW }

## Seconds the Delete stays locked (DS rule: a destructive button is born disabled).
const DELETE_ARM := 1.0
const TIP_DELETE := "Hold to delete this preset"
const TEXT_DELETE_TAP := "Hold to delete"
const DEFAULT_ID := &"default"
const DEFAULT_NAME := "Default"
## Width of the dropdown and of the name field (base px).
const PICK_W := 64

@export var presets_enabled := true:
	set(value):
		presets_enabled = value
		_show_mode()
## A built-in "Default" first entry (the FX panels). Off: no such entry and a [Default] button.
@export var builtin := true:
	set(value):
		builtin = value
		if not builtin and selected_id == DEFAULT_ID:
			selected_id = _items[0].id if not _items.is_empty() else &""
		_show_mode()
## Unsaved changes in the current preset (the `*`).
@export var dirty := false:
	set(value):
		dirty = value
		dirty_known = true
		if save_bar:
			save_bar.dirty = value
		_sync_names()

## Put in front of every new id (the panel's file prefix: "fx_" for a preset, "fxc_" for a comp),
## so the repeated-name check matches the ids the panel lists.
var id_prefix := ""
## Name of the built-in first entry (DEFAULT_ID): "Default" for presets, "None" for comps.
var default_name := DEFAULT_NAME:
	set(value):
		default_name = value
		_sync_names()
## Someone set `dirty` (a wired panel). False = Save stays enabled.
var dirty_known := false
var mode := Mode.NORMAL
## Current preset id (DEFAULT_ID = the built-in defaults).
var selected_id: StringName = DEFAULT_ID
# [{id, name}] without Default.
var _items: Array[Dictionary] = []

var _normal: HBoxContainer
var _dropdown: UIDropdown
var _preset_save: UITextButton
## Old panels read these by name (top.presets.get("_save") / "_default") to set tooltips or disable:
## kept as the VISIBLE button until every panel is on the new save bar (Teteu, T1b–T3).
var _save: UITextButton:
	get:
		return _preset_save if presets_enabled or save_bar == null else save_bar.save_button
var _default: UITextButton:
	get:
		return save_bar.default_button if save_bar else null
var _new: UITextButton
var _default_btn: UITextButton  # builtin off: the factory values on the active preset.
var _delete: UITextButton
var _revert: UITextButton
var _save_hold: UIHoldConfirm
## The corner of a panel without presets (presets_enabled off). Bind SavedSettings here.
var save_bar: UISaveBar
var _new_row: HBoxContainer
var _field: UITextField
var _create: UITextButton
var _delete_hold: UIHoldConfirm
# The preset the Delete's lock last ran for (picking another one locks it again).
var _armed_for: StringName = &""


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	_normal = _row()
	save_bar = UISaveBar.new()
	save_bar.relay = self
	_normal.add_child(save_bar)
	_default_btn = _button("Default", "The factory values (the scene) on the active preset; not saved until Save")
	_default_btn.pressed.connect(func() -> void: default_requested.emit())
	_normal.add_child(_default_btn)
	_dropdown = UIDropdown.new()
	_dropdown.custom_minimum_size.x = PICK_W
	_dropdown.clip_text = true
	_dropdown.tooltip_text = "Presets. * = unsaved changes: picking another preset discards them"
	_dropdown.item_selected.connect(_on_picked)
	_normal.add_child(_dropdown)
	_revert = _button("Revert", UISaveBar.TIP_REVERT)
	_revert.pressed.connect(func() -> void: revert_requested.emit())
	_normal.add_child(_revert)
	_preset_save = _button("Save", UISaveBar.TIP_SAVE_PRESET)
	_save_hold = UIHoldConfirm.new()
	_save_hold.hold_time = UISaveBar.SAVE_HOLD
	_save_hold.shape = UIHoldConfirm.Shape.AUTO
	_preset_save.add_child(_save_hold, false, Node.INTERNAL_MODE_FRONT)
	_save_hold.confirmed.connect(func() -> void: save_requested.emit(selected_id))
	_save_hold.tapped.connect(func() -> void: UISnackbar.post_tool(self, UISaveBar.TEXT_TAP, UISnackbar.Kind.INFO))
	_normal.add_child(_preset_save)
	_new = _button("New", "A new preset with the values on screen")
	_new.pressed.connect(func() -> void: set_mode(Mode.NEW))
	_normal.add_child(_new)
	_delete = _button("Delete", TIP_DELETE)
	_delete_hold = UIHoldConfirm.new()
	_delete_hold.style = UIHoldConfirm.Style.DELETE
	_delete_hold.shape = UIHoldConfirm.Shape.AUTO
	_delete_hold.arm_time = DELETE_ARM
	_delete.add_child(_delete_hold, false, Node.INTERNAL_MODE_FRONT)
	_delete_hold.confirmed.connect(_on_delete)
	_delete_hold.tapped.connect(func() -> void: UISnackbar.post_tool(self, TEXT_DELETE_TAP, UISnackbar.Kind.INFO))
	_delete_hold.armed.connect(_sync_names)
	_normal.add_child(_delete)

	_new_row = _row()
	_field = UITextField.new()
	_field.placeholder_text = "Preset name"
	_field.custom_minimum_size.x = PICK_W
	_field.max_length = 24
	_field.text_changed.connect(func(_t: String) -> void: _validate())
	_field.text_submitted.connect(func(_t: String) -> void:
		if not _create.disabled:
			_on_create())
	_new_row.add_child(_field)
	_create = _button("Create", "")
	_create.variant = UITextButton.Variant.PRIMARY
	_create.pressed.connect(_on_create)
	_new_row.add_child(_create)
	var cancel_new := _button("Cancel", "")
	cancel_new.variant = UITextButton.Variant.GHOST
	cancel_new.pressed.connect(set_mode.bind(Mode.NORMAL))
	_new_row.add_child(cancel_new)
	_sync_names()
	_show_mode()


## The list (without Default): [{id: StringName, name: String}]. Keeps the selection if it is
## still there, else Default.
func set_presets(items: Array) -> void:
	_items.clear()
	for it: Dictionary in items:
		_items.append({id = StringName(it.id), name = String(it.get("name", it.id))})
	if not _has(selected_id):
		selected_id = DEFAULT_ID if builtin or _items.is_empty() else _items[0].id
	_sync_names()


## Ids in dropdown order (Default first).
func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if builtin:
		out.append(DEFAULT_ID)
	for it in _items:
		out.append(it.id)
	return out


## Shows `id` as current (no signal; dirty off).
func select(id: StringName) -> void:
	selected_id = id if _has(id) else (DEFAULT_ID if builtin or _items.is_empty() else _items[0].id)
	dirty = false
	_sync_names()


func set_mode(m: Mode) -> void:
	mode = m
	if m != Mode.NEW and _field.has_focus():
		_field.release_focus()  # Space goes back to the game.
	if m == Mode.NEW:
		_field.text = ""
		_validate()
	_show_mode()
	if m == Mode.NEW and is_inside_tree():
		_field.grab_focus.call_deferred()


## Call it after writing. `what` = a result KIND (&"saved"...: UISaveBar.RESULT_TEXT) or a text.
## OK = tool snackbar Ok ("Preset saved: <name>" for a save with presets), dirty off; an error =
## snackbar Error. The "ok" on the button already played when the hold filled.
func show_result(err: Error, what: Variant = &"saved") -> void:
	if err == OK and dirty_known:
		dirty = false
	if not presets_enabled:
		save_bar.show_result(err, what)
		return
	var saved: bool = (what is StringName and what == &"saved") or (what is String and what == "Saved")
	var msg: String = ("Preset saved: %s" % display_name(selected_id)) if err == OK and saved else UISaveBar.result_text(err, what)
	UISnackbar.post_tool(self, msg, UISnackbar.Kind.OK if err == OK else UISnackbar.Kind.ERROR)


## The save bar's requests (presets_enabled off) also come out of this bar's own signals.
func _on_save_bar(what: StringName) -> void:
	match what:
		&"save":
			save_requested.emit(selected_id)
		&"revert":
			revert_requested.emit()
		&"default":
			default_requested.emit()


## Someone listens to this request on this bar (the save bar asks: a Revert nobody hears stays off).
func _relay_listens(what: StringName) -> bool:
	return what == &"revert" and revert_requested.get_connections().size() > 0


func display_name(id: StringName) -> String:
	if id == DEFAULT_ID:
		return default_name
	for it in _items:
		if it.id == id:
			return it.name
	return String(id)


## File id of a display name: lowercase, "_" for anything that isn't a letter or digit.
static func slug(display: String) -> StringName:
	var out := ""
	for ch in display.strip_edges().to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return StringName(out.trim_prefix("_").trim_suffix("_"))


## The id a new preset named `display` gets: id_prefix + slug ("" or "default" stay bare).
func new_id(display: String) -> StringName:
	var id := slug(display)
	return id if id == &"" or id == DEFAULT_ID else StringName(id_prefix + id)


## Why `display` can't be a new preset ("" = it can).
func name_problem(display: String) -> String:
	var id := new_id(display)
	if id == &"":
		return "Type a name"
	if id == DEFAULT_ID:
		return "\"%s\" is built in" % default_name
	if _has(id):
		return "A preset with this name already exists"
	return ""


func _validate() -> void:
	var problem := name_problem(_field.text)
	_create.disabled = problem != ""
	_create.tooltip_text = problem if problem != "" else "Creates the preset with the values on screen"
	# Empty is not an error yet (placeholder shows); a typed bad name is.
	_field.invalid = problem != "" and _field.text.strip_edges() != ""
	_field.tooltip_text = problem


func _on_create() -> void:
	var display := _field.text.strip_edges()
	if name_problem(display) != "":
		return
	var id := new_id(display)
	_items.append({id = id, name = display})
	selected_id = id
	dirty = false
	set_mode(Mode.NORMAL)
	_sync_names()
	create_requested.emit(id, display)


func _on_delete() -> void:
	var id := selected_id
	_items.assign(_items.filter(func(it: Dictionary) -> bool: return it.id != id))
	selected_id = DEFAULT_ID if builtin or _items.is_empty() else _items[0].id
	dirty = false
	set_mode(Mode.NORMAL)
	_sync_names()
	delete_requested.emit(id)
	preset_selected.emit(selected_id)


func _on_picked(index: int) -> void:
	var id: StringName = ids()[index]
	selected_id = id
	dirty = false
	_sync_names()
	preset_selected.emit(id)


func _has(id: StringName) -> bool:
	return (builtin and id == DEFAULT_ID) or _items.any(func(it: Dictionary) -> bool: return it.id == id)


func _sync_names() -> void:
	if _dropdown == null:
		return
	_dropdown.clear()
	var all := ids()
	for i in all.size():
		var n := display_name(all[i])
		_dropdown.add_item(n + "*" if dirty and all[i] == selected_id else n)
	_dropdown.select(all.find(selected_id))
	var on_builtin := builtin and selected_id == DEFAULT_ID
	if on_builtin:
		_preset_save.disabled = true
		_preset_save.tooltip_text = "%s is built in: use New to keep these values" % default_name
	else:
		_preset_save.disabled = dirty_known and not dirty
		_preset_save.tooltip_text = UISaveBar.TIP_SAVE_OFF if _preset_save.disabled else UISaveBar.TIP_SAVE_PRESET
	# A Revert nobody listens to (panel not wired yet) stays off.
	_revert.disabled = not dirty or revert_requested.get_connections().is_empty()
	_revert.tooltip_text = UISaveBar.TIP_REVERT if not _revert.disabled else UISaveBar.TIP_REVERT_OFF
	# Delete: off on the built-in one; any other preset picked = locked again (countdown), then hold.
	if on_builtin or (not builtin and _items.size() < 2):
		_delete_hold.disarm()
		_delete.disabled = true
	elif selected_id != _armed_for:
		_delete.disabled = false
		_delete_hold.arm()
	else:
		_delete.disabled = _delete_hold.arming()
	_armed_for = selected_id
	_delete.tooltip_text = ("%s is built in: it can't be deleted" % default_name) if on_builtin \
			else ("The last preset can't be deleted" if not builtin and _items.size() < 2 else TIP_DELETE)


func _show_mode() -> void:
	if _normal == null:
		return
	_normal.visible = mode == Mode.NORMAL
	_new_row.visible = mode == Mode.NEW
	save_bar.visible = not presets_enabled
	for c: Control in [_dropdown, _revert, _preset_save, _new, _delete]:
		c.visible = presets_enabled
	_default_btn.visible = presets_enabled and not builtin
	_sync_names()


func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	add_child(r, false, Node.INTERNAL_MODE_FRONT)
	return r


func _button(text: String, tip: String) -> UITextButton:
	var b := UITextButton.new()
	b.text = text
	b.tooltip_text = tip
	return b
