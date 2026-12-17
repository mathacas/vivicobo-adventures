@tool
class_name UIChoiceRow
extends HBoxContainer
## Labeled exclusive selection: "Mask  [ All ][ Center ][ Edges ]". A fixed-width label (so rows
## line up from one block to the next) + one toggle UITextButton per option, ONE selected (a
## ButtonGroup that can't be unpressed). Use it for 2 to 5 short options that are all worth
## seeing; more options or little room: UIDropdown. Two options that are not on / off (Circle /
## Rect) are a choice, not a toggle.
##   selected = -1: none lit (an old value between two options, until someone clicks).
##   disabled: the whole row grays out IN PLACE (label MUTED, buttons disabled); never hide it.

signal choice_selected(index: int)

## Text on the left ("" = no label column).
@export var label := "Mask":
	set(value):
		label = value
		_sync_label()
## Width of the label column (base px). Same value in every row of a panel.
@export_range(0, 120, 1) var label_width := UIPalette.LABEL_COLUMN:
	set(value):
		label_width = value
		_sync_label()
@export var options := PackedStringArray(["All", "Center", "Edges"]):
	set(value):
		options = value
		_build()
## Index of the lit option (-1 = none).
@export var selected := 0:
	set(value):
		selected = clampi(value, -1, options.size() - 1)
		_sync_buttons()
@export var disabled := false:
	set(value):
		disabled = value
		_sync_buttons()
		_sync_label()
## The value differs from the official / factory one: the name in TEXT_CHANGED (blue). Set by
## UIFxBlock.set_changed (which also puts the official value in the tooltip).
@export var changed := false:
	set(value):
		changed = value
		_sync_label()

var _label: UILabel
var _group := ButtonGroup.new()
var _buttons: Array[UITextButton] = []
var _option_disabled := {}  # index -> true


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	_label = UILabel.new()
	_label.name = "Label"
	add_child(_label, false, Node.INTERNAL_MODE_FRONT)
	_sync_label()
	_build()


## The option buttons, in order (read-only use: tooltips, tests).
func buttons() -> Array[UITextButton]:
	return _buttons


## Grays out one option only (e.g. an art that doesn't exist yet).
func set_option_disabled(index: int, on: bool) -> void:
	if on:
		_option_disabled[index] = true
	else:
		_option_disabled.erase(index)
	_sync_buttons()


## Shows `index` lit without emitting choice_selected (syncing with the real value).
func set_selected_no_signal(index: int) -> void:
	selected = index


func _build() -> void:
	for b in _buttons:
		remove_child(b)
		b.queue_free()
	_buttons.clear()
	for i in options.size():
		var b := UITextButton.new()
		b.text = options[i]
		b.toggle_mode = true
		b.button_group = _group
		b.pressed.connect(_on_pressed.bind(i))
		add_child(b)
		_buttons.append(b)
	_sync_buttons()


func _on_pressed(i: int) -> void:
	if i == selected:
		_sync_buttons()  # Clicking the lit one keeps it lit.
		return
	selected = i
	choice_selected.emit(i)


func _sync_buttons() -> void:
	for i in _buttons.size():
		var b := _buttons[i]
		b.set_pressed_no_signal(i == selected)
		b.disabled = disabled or _option_disabled.has(i)


func _sync_label() -> void:
	if _label == null:
		return
	_label.text = label
	_label.visible = label != ""
	_label.custom_minimum_size.x = label_width
	_label.add_theme_color_override(&"font_color", UIPalette.TEXT_DISABLED if disabled
			else (UIPalette.TEXT_CHANGED if changed else UIPalette.TEXT))
