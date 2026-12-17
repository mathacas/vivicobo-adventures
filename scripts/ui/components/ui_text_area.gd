@tool
class_name UITextArea
extends TextEdit
## Text area of the design system: several lines (notes, a bug report's text). The same skin and
## colours as UITextField (theme type TextEdit: "field_normal" / "field_focus"), the caret blinking
## in YELLOW. Lines wrap at the box's width; `lines` sets the height (whole rows of the UI font).
## Takes focus on click (UIFocusCursor.holds_focus: the menu's cursor never takes it away); Esc
## releases it (Space goes back to the game).
## Clipping: a TextEdit clips its text at its OWN edge, so a scrolled line touched the field's dark
## border. In the game the area sits inside a frame (a PanelContainer it makes in its own place,
## drawing the field skin, focus look included) and has no margins of its own: the text is cut
## exactly at the inside of the padding. In the editor it stays as it is (nothing reparented).

## Rows of text the box shows (its minimum height).
@export_range(2, 20, 1) var lines := 4:
	set(value):
		lines = value
		_size_to_lines()

## The frame that draws the skin around the text (null in the editor).
var frame: PanelContainer
var _boxes: Array[StyleBox] = []  # The field skin [normal, focus], taken before the area goes empty.


func _init() -> void:
	focus_mode = Control.FOCUS_CLICK
	context_menu_enabled = false
	caret_blink = true
	wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	scroll_fit_content_height = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	if not Engine.is_editor_hint():
		_frame_up.call_deferred()  # The parent may still be setting up its children.
	_size_to_lines()


## Moves the area into its frame: the frame takes its place, size flags and minimum width.
func _frame_up() -> void:
	var p := get_parent()
	if p == null or frame:
		return
	frame = PanelContainer.new()
	frame.name = name + "Frame"
	frame.size_flags_horizontal = size_flags_horizontal
	frame.size_flags_vertical = size_flags_vertical
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.tooltip_text = tooltip_text
	var at := get_index()
	p.add_child(frame)
	p.move_child(frame, at)
	reparent(frame, false)
	_boxes = [get_theme_stylebox(&"normal"), get_theme_stylebox(&"focus")]  # The skin, before going empty.
	var empty := StyleBoxEmpty.new()
	for s: StringName in [&"normal", &"focus", &"read_only"]:
		add_theme_stylebox_override(s, empty)
	focus_entered.connect(_sync_frame)
	focus_exited.connect(_sync_frame)
	_sync_frame()
	_size_to_lines()


## The frame draws the field skin: field_focus while the text has the focus.
func _sync_frame() -> void:
	if frame == null or _boxes.is_empty():
		return
	frame.add_theme_stylebox_override(&"panel", _boxes[1] if has_focus() else _boxes[0])


func _size_to_lines() -> void:
	if not is_inside_tree():
		return
	var box := get_theme_stylebox(&"normal")
	var pad := box.get_minimum_size().y if box else 0.0  # 0 once framed: the frame adds the padding.
	custom_minimum_size.y = get_line_height() * lines + pad


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		release_focus()
		accept_event()
