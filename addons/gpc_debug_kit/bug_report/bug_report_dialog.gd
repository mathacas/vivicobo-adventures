class_name BugReportDialog
extends Control
## The Ctrl+B report dialog (docs/arquitetura.md, rule 68), a DS block: "the scene places, the
## script fills" (bug_report_dialog.tscn). A UIModal (dims, blocks, pauses) with two modes:
## NORMAL: a debug UIFloatPanel "Report", no separate draw mode:
##   [pens][Thin Thick][Pen Eraser Stamp][Undo][Clear] | [½ 1× ⛶]  |  Type [Bug][Idea], Title, Assign to
##   [ the screenshot (VIEW box: nothing over it)              ]  |  Text (several lines)
##   [ ½ = all of it; 1× = real pixels, scrolls   ]  |  Tags (toggles)
##   ..................... [Attach screenshot ●] [Cancel] [Submit]
## Thin / Thick = 1 / 2 pen units, unit = max(1, round(image height / gpc_debug_kit/ui/base_height)):
## 1 and 2 px on a 360 px tall capture, 3 and 6 px on a 1080p one.
## FULL SCREEN (⛶): the screenshot on the whole screen, opening at Fit (all of it visible; Fit / 1× /
## 2× in SCREEN px, the kit's UI scale taken out; whole steps in a pixel-art game, any Fit in an HD
## one), drawn on right there, and a floating
## panel over it (drag it by its header) with the tools AND the whole form; its minimize button (or
## Esc) goes back to normal. The SAME nodes move between the two (tools, form, footer, the pad):
## nothing drawn, stamped or typed is lost.
## Left button draws (or erases, or stamps), right takes the last thing back (on a stamp, in Stamp:
## takes that stamp off). Putting stamp N adds the line "N. " at the end of the text.
## Submit is a plain click (it saves something new: DS rule, hold only to overwrite or destroy). After
## it: show_done(result) = "Saved in <folder>" + [Open folder] (a build) or "Task created on the
## board" (the editor) + [Close].
## Contract (BugReporter): open(image, people), signals submitted(report) / cancelled /
## open_folder_requested(path), show_error(text), show_done(result), close(). The report: kind
## ("bug" / "idea"), title, text, assignee, tags, image (the screenshot with the strokes and stamps,
## or null when Attach is off). Never captures, saves, opens folders nor reads a global key. Tool
## text: English. The layout never depends on the image's size (the view is a fixed box): no overlap
## at any window size (1280x720, full screen 1920x1080...).
## The ⛶ and minimize glyphs are drawn in code (GlyphIcon) until the icon sheet has them.

signal submitted(report: Dictionary)
signal cancelled
signal open_folder_requested(path: String)

const KINDS := ["Bug", "Idea"]
## The report's tags (BugReport.TAGS; any subset).
const TAGS: Array[String] = ["UI", "UX", "Code", "Logic", "Animation", "Shader/VFX", "Art", "Audio",
		"Level", "Performance"]
## The picture's box (kit px): fixed, whatever the image. ½ = the whole picture fits (a 640x360
## base at half size; 1/n for a bigger one), 1× = its real pixels, scrolling.
const VIEW := Vector2i(320, 180)
## The fields' column (base px).
const SIDE_W := 190
## The done screen's width (base px): a folder path reads on one or two lines.
const DONE_W := 300
## Tools: 0 Pen, 1 Eraser, 2 Stamp.
const TOOLS := ["Pen", "Eraser", "Stamp"]
## Full screen zoom steps: 0 Fit (the whole picture), 1 = 1×, 2 = 2× (screen px per image px).
const FULL_STEPS := ["Fit", "1×", "2×"]
## The kit's reference height (kit_ui_frame.gd): the pen unit grows with the capture past it.
const SETTING_BASE_HEIGHT := "gpc_debug_kit/ui/base_height"
const BASE_HEIGHT := 360

@onready var modal: UIModal = %Modal
@onready var window: UIFloatPanel = %Window
@onready var view: ScrollContainer = %View
@onready var view_holder: Control = %ViewHolder
@onready var zoom_bar: HBoxContainer = %ZoomBar
@onready var pad: UISketchPad = %Pad
@onready var no_shot: Control = %NoShot
@onready var tools: HBoxContainer = %Tools
@onready var side: VBoxContainer = %Side
@onready var form: UIFxBlock = %Form
@onready var text_area: UITextArea = %Text
@onready var tags_box: HFlowContainer = %Tags
@onready var error_label: Label = %Error
@onready var footer: HBoxContainer = %Footer
@onready var done_box: VBoxContainer = %Done
@onready var done_text: Label = %DoneText
@onready var done_buttons: HBoxContainer = %DoneButtons
@onready var full_layer: Control = %FullLayer
@onready var full_view: ScrollContainer = %FullView
@onready var full_panel: UIFloatPanel = %FullPanel
@onready var full_body: VBoxContainer = %FullBody

var kind_row: UIChoiceRow
var title_field: UITextField
var assign_pick: UIDropdown
var attach_switch: UIToggleSwitch
var cancel_button: UITextButton
var submit_button: UITextButton
var pens: UIColorChoice
var width_row: UIChoiceRow
var tool_row: UIChoiceRow
var zoom_row: UIChoiceRow
## Full screen's zoom (FULL_STEPS), first row of the floating panel.
var full_zoom_row: UIChoiceRow
var full_zoom_bar := HBoxContainer.new()
var full_button: UITextButton
var minimize_button: UITextButton
var tag_buttons := {}  # tag -> UITextButton
var open_folder_button: UITextButton
var close_button: UITextButton
var people := PackedStringArray()
## Full screen on (the ⛶ mode).
var full := false
var _folder := ""


## A skin's vector icon (UISkin.flat.icon_texture by name, duck typed: rule 66) inside a button,
## in the button's font colour. Only under a skin (`texture_for` is null in pixel).
class SkinIcon extends Control:
	const SIDE := 9
	var icon_name := &""

	static func texture_for(item: CanvasItem, n: StringName, side: float) -> Texture2D:
		if UISkin.flat == null or not UISkin.flat.has_method(&"icon_texture") or not item.is_inside_tree():
			return null
		return UISkin.flat.call(&"icon_texture", n, roundi(side * item.get_global_transform_with_canvas().get_scale().y))

	func _init(n: StringName) -> void:
		icon_name = n
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var b := get_parent() as Button
		var c := b.get_theme_color(&"font_disabled_color" if b.disabled else &"font_color") if b else UIPalette.TEXT
		var tex := texture_for(self, icon_name, SIDE)
		if tex:
			draw_texture_rect(tex, Rect2(((size - Vector2(SIDE, SIDE)) / 2.0).floor(), Vector2(SIDE, SIDE)), false, c)


## A small glyph drawn in whole pixels in the parent button's font colour: FULL = four corners (⛶),
## MINIMIZE = a bar at the bottom. Stands in until the icon sheet has them.
class GlyphIcon extends Control:
	enum Glyph { FULL, MINIMIZE }
	const SIDE := 7
	var glyph := Glyph.FULL

	func _init(g: Glyph) -> void:
		glyph = g
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var b := get_parent() as Button
		var c := b.get_theme_color(&"font_disabled_color" if b.disabled else &"font_color") if b else UIPalette.WHITE
		var skin := SkinIcon.texture_for(self, &"full" if glyph == Glyph.FULL else &"minimize", SkinIcon.SIDE)
		if skin:  # The skin's vector icon (rule 79).
			draw_texture_rect(skin, Rect2(((size - Vector2(SkinIcon.SIDE, SkinIcon.SIDE)) / 2.0).floor(), Vector2(SkinIcon.SIDE, SkinIcon.SIDE)), false, c)
			return
		var o := ((size - Vector2(SIDE, SIDE)) / 2.0).floor()
		if glyph == Glyph.MINIMIZE:
			draw_rect(Rect2(o + Vector2(0, SIDE - 2), Vector2(SIDE, 2)), c)
			return
		for corner: Vector2 in [Vector2.ZERO, Vector2(SIDE - 3, 0), Vector2(0, SIDE - 3), Vector2(SIDE - 3, SIDE - 3)]:
			var horiz_y := 0.0 if corner.y == 0 else 2.0
			var vert_x := 0.0 if corner.x == 0 else 2.0
			draw_rect(Rect2(o + corner + Vector2(0, horiz_y), Vector2(3, 1)), c)
			draw_rect(Rect2(o + corner + Vector2(vert_x, 0), Vector2(1, 3)), c)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	modal.pause_game = true
	modal.free_on_close = false
	modal.close_on_back = false  # Back: _input (a focused text first lets go).
	modal.close_on_dim_click = false  # A stray click never loses a report.
	window.show_close = true
	window.draggable = false
	window.closed.connect(_cancel)
	full_panel.draggable = true
	full_panel.show_close = false  # Minimize goes back; Cancel is in the footer.
	# Spacing from the DS tokens (no loose numbers).
	(get_node(^"%Body") as BoxContainer).add_theme_constant_override(&"separation", UIPalette.SPACE_XL)
	(get_node(^"%Columns") as BoxContainer).add_theme_constant_override(&"separation", UIPalette.SPACE_SECTION)
	(get_node(^"%Left") as BoxContainer).add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	side.add_theme_constant_override(&"separation", UIPalette.SPACE_XL)
	full_body.add_theme_constant_override(&"separation", UIPalette.SPACE_XL)
	for box: BoxContainer in [tools, footer, done_buttons, zoom_bar, full_zoom_bar]:
		box.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	tags_box.add_theme_constant_override(&"h_separation", UIPalette.SPACE_M)
	tags_box.add_theme_constant_override(&"v_separation", UIPalette.SPACE_M)
	# The scroll bars sit OUTSIDE the picture's VIEW box (a strip reserved right and below): at 1× the
	# picture area stays the whole VIEW; at ½ the strips are just empty.
	view_holder.custom_minimum_size = Vector2(VIEW) + bars_room()
	# The dialog picks the steps (in screen px, see set_full_zoom). `snap_zoom` came in 1.6.1: a
	# project seed from before keeps snapping (still works), so it is never named statically here.
	if &"snap_zoom" in pad:
		pad.set(&"snap_zoom", false)
	pad.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	side.custom_minimum_size.x = SIDE_W
	error_label.add_theme_color_override(&"font_color", UIPalette.RED)
	form.look = UIGroupPanel.Look.NONE
	form.title = ""
	_build_tools()
	_build_zoom_bar()
	_build_form()
	_build_footer()
	_build_done()
	pad.changed.connect(_sync)
	pad.stamp_placed.connect(_add_stamp_line)
	error_label.visible = false
	full_layer.visible = false


func _build_tools() -> void:
	pens = UIColorChoice.new()
	pens.colors = UISketchPad.PEN_COLORS
	pens.names = UISketchPad.PEN_NAMES
	pens.tooltip_text = "Pen colour (stamps use it too)"
	pens.color_selected.connect(func(i: int) -> void:
		pad.pen_color = UISketchPad.PEN_COLORS[i]
		if tool_row.selected == 1:
			_set_tool(0))  # Picking a colour while erasing = drawing again.
	tools.add_child(pens)
	_group_gap(tools)
	width_row = _choice(tools, ["Thin", "Thick"], "Pen / eraser width (follows the screenshot's size)")
	_group_gap(tools)
	width_row.choice_selected.connect(func(i: int) -> void: pad.pen_width = pen_unit() * (i + 1))
	tool_row = _choice(tools, TOOLS,
			"Pen draws; Eraser brings the picture back; Stamp puts a numbered disc (right click on one takes it off)")
	tool_row.choice_selected.connect(_set_tool)
	_group_gap(tools)
	for spec: Array in [["Undo", "Take the last stroke or stamp back (also the right button)", pad.undo, &"undo"],
			["Clear", "Take every stroke and stamp back", pad.clear, &"clear"]]:
		var b := UITextButton.new()
		b.text = spec[0]
		b.tooltip_text = spec[1]
		b.pressed.connect(spec[2])
		if UISkin.flat and UISkin.flat.has_method(&"icon_texture"):
			# A skin: an icon button (the tooltip names it), the history group reads as one.
			b.text = ""
			b.tooltip_text = spec[0] + ": " + spec[1]
			b.custom_minimum_size = Vector2(UIPalette.ROW_HEIGHT, UIPalette.ROW_HEIGHT)
			b.add_child(SkinIcon.new(spec[3]))
		tools.add_child(b)


## A skin: room between the toolbar's groups (colour | width | tool | history | zoom), so 15 equal
## pills read as 5 groups. Pixel: none (its output stays as it was).
func _group_gap(parent: Control) -> void:
	if UISkin.flat == null:
		return
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size = Vector2(UIPalette.SPACE_XL, 0)
	parent.add_child(gap)


## ½ · 1× · ⛶ at the right end of the edit bar, ABOVE the picture (never covering it), after a
## divider. Normal mode only (full screen has its own Fit · 1× · 2×; its minimize goes back).
func _build_zoom_bar() -> void:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var divider := UIDivider.new()
	tools.add_child(spacer)
	tools.add_child(divider)
	tools.move_child(zoom_bar, -1)
	_zoom_parts = [spacer, divider, zoom_bar]
	zoom_row = _choice(zoom_bar, ["½", "1×"], "½: the whole picture. 1×: its real pixels, sharp (drag with the middle button)")
	zoom_row.choice_selected.connect(func(i: int) -> void: set_zoom(0.5 if i == 0 else 1.0))
	full_zoom_row = _choice(full_zoom_bar, FULL_STEPS,
			"Fit: the whole picture on the screen. 1×: its real pixels. 2×: twice (drag with the middle button)")
	full_zoom_row.choice_selected.connect(set_full_zoom)
	full_body.add_child(full_zoom_bar)
	full_body.move_child(full_zoom_bar, 0)
	full_button = _glyph_button(GlyphIcon.Glyph.FULL, "Full screen: the whole picture on the screen, the form floating over it")
	full_button.pressed.connect(set_full.bind(true))
	zoom_bar.add_child(full_button)
	minimize_button = _glyph_button(GlyphIcon.Glyph.MINIMIZE, "Back to the normal view (Esc). Nothing is lost")
	minimize_button.pressed.connect(set_full.bind(false))
	full_panel.header.add_action(minimize_button)


func _glyph_button(g: GlyphIcon.Glyph, tip: String) -> UITextButton:
	var b := UITextButton.new()
	b.text = ""
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(UIPalette.ROW_HEIGHT, UIPalette.ROW_HEIGHT)
	b.add_child(GlyphIcon.new(g))
	return b


func _choice(parent: Control, options: Array, tip: String) -> UIChoiceRow:
	var row := UIChoiceRow.new()
	row.label = ""
	row.options = PackedStringArray(options)
	row.tooltip_text = tip
	parent.add_child(row)
	return row


func _build_form() -> void:
	kind_row = UIChoiceRow.new()
	kind_row.label = "Type"
	kind_row.options = PackedStringArray(KINDS)
	kind_row.tooltip_text = "Bug: something is wrong (goes to the backlog). Idea: something to try (the ideas board)"
	form.add_row(kind_row)
	title_field = UITextField.new()
	title_field.placeholder_text = "Short title (needed)"
	form.add_param("Title", title_field, "One line: what happened, or the idea")
	assign_pick = UIDropdown.new()
	assign_pick.tooltip_text = "Who takes it (optional)"
	form.add_param("Assign to", assign_pick, assign_pick.tooltip_text)
	# The fields fill the column after the names (the grid's control column).
	var field_w := SIDE_W - UIPalette.LABEL_COLUMN - UIPalette.SPACE_XXL
	title_field.custom_minimum_size.x = field_w
	assign_pick.custom_minimum_size.x = field_w
	text_area.tooltip_text = "Details (optional): several lines. A stamp adds its \"N. \" line here"
	for tag in TAGS:
		var b := UITextButton.new()
		b.text = tag
		b.toggle_mode = true
		b.tooltip_text = "Tag: %s (any you want)" % tag
		tags_box.add_child(b)
		tag_buttons[tag] = b


func _build_footer() -> void:
	attach_switch = UIToggleSwitch.new()
	attach_switch.text = "Attach screenshot"
	attach_switch.tooltip_text = "Save the screenshot (with your drawing and stamps) with the report"
	attach_switch.button_pressed = true
	attach_switch.toggled.connect(func(_on: bool) -> void: _sync())
	footer.add_child(attach_switch)
	_group_gap(footer)
	cancel_button = UITextButton.new()
	cancel_button.text = "Cancel"
	cancel_button.tooltip_text = "Close without sending"
	cancel_button.pressed.connect(_cancel)
	footer.add_child(cancel_button)
	submit_button = UITextButton.new()
	submit_button.text = "Submit"
	submit_button.variant = UITextButton.Variant.PRIMARY
	submit_button.tooltip_text = "Send the report (a plain click: it saves something new)"
	submit_button.pressed.connect(submit)
	footer.add_child(submit_button)


func _build_done() -> void:
	open_folder_button = UITextButton.new()
	open_folder_button.text = "Open folder"
	open_folder_button.tooltip_text = "Opens the folder the report was saved in"
	open_folder_button.pressed.connect(func() -> void: open_folder_requested.emit(_folder))
	done_buttons.add_child(open_folder_button)
	close_button = UITextButton.new()
	close_button.text = "Close"
	close_button.variant = UITextButton.Variant.PRIMARY
	close_button.pressed.connect(_cancel)
	done_buttons.add_child(close_button)
	done_box.custom_minimum_size.x = DONE_W
	done_box.add_theme_constant_override(&"separation", UIPalette.SPACE_XL)


func _input(event: InputEvent) -> void:
	if modal.is_open() and event.is_action_pressed(&"ui_cancel"):
		var f := get_viewport().gui_get_focus_owner()
		if f and (f is LineEdit or f is TextEdit):
			return  # The text lets go first (its own Esc).
		get_viewport().set_input_as_handled()
		if full:
			set_full(false)  # Esc in full screen = minimize (nothing lost).
		else:
			_cancel()


## Opens the dialog over `image` (null = no screenshot), `assignees` for "Assign to" (empty = grayed).
func open(image: Image, assignees := PackedStringArray()) -> void:
	set_full(false)
	people = assignees
	pad.image = image
	pad.pen_color = UISketchPad.PEN_COLORS[0]
	pad.pen_width = pen_unit()
	pens.set_selected_no_signal(0)
	width_row.set_selected_no_signal(0)
	_set_tool(0)
	set_zoom(0.5)
	kind_row.set_selected_no_signal(0)
	title_field.text = ""
	text_area.text = ""
	for b: UITextButton in tag_buttons.values():
		b.set_pressed_no_signal(false)
	assign_pick.clear()
	assign_pick.add_item("Nobody")
	for p in people:
		assign_pick.add_item(p)
	assign_pick.select(0)
	form.set_control_enabled(assign_pick, not people.is_empty())
	attach_switch.set_pressed_no_signal(image != null)
	attach_switch.disabled = image == null
	error_label.visible = false
	_show_done(false)
	modal.open()
	_sync()
	title_field.grab_focus()


## 1 = the picture's real pixels (sharp; scroll / middle drag). Below 1 (½) = the whole picture in
## the box (1/2 for 640x360; 1/n for a bigger capture). Full screen: set_full_zoom.
func set_zoom(z: float) -> void:
	if z >= 1.0 or full:
		pad.zoom = 1.0
	else:
		pad.zoom = fit_zoom()
	zoom_row.set_selected_no_signal(0 if z < 1.0 and not full else 1)
	view.scroll_horizontal = 0
	view.scroll_vertical = 0


## Room the view's scroll bars take (their thickness + the theme's gap), kept outside VIEW.
func bars_room() -> Vector2:
	return Vector2(view.get_v_scroll_bar().get_combined_minimum_size().x + view.get_theme_constant(&"scrollbar_h_separation"),
			view.get_h_scroll_bar().get_combined_minimum_size().y + view.get_theme_constant(&"scrollbar_v_separation"))


## The picture area of the view now (VIEW: the bars sit outside it).
func picture_rect() -> Rect2:
	return Rect2(view.global_position, Vector2(VIEW))


## The zoom that fits the whole picture in VIEW (1/n, at most 1/2... or 1 for a small picture).
func fit_zoom() -> float:
	if pad.image == null:
		return 0.5
	var s := pad.image.get_size()
	var n := maxi(ceili(maxf(float(s.x) / VIEW.x, float(s.y) / VIEW.y)), 1)
	return 1.0 / n


## Full screen on / off. The same tools, form, footer and pad move between the two layouts.
func set_full(on: bool) -> void:
	if on == full:
		return
	full = on
	for c in _zoom_parts:
		c.visible = not on
	if on:
		_zoom_before_full = pad.zoom
		_move(pad, full_view)
		set_full_zoom(0)
		_move(tools, full_body)
		_move(side, full_body)
		_move(footer, full_body)
		window.visible = false
		full_layer.visible = true
		_place_full_panel.call_deferred()
	else:
		_move(pad, view)
		_move(tools, get_node(^"%Left"), 0)
		_move(side, get_node(^"%Columns"), 1)
		_move(footer, get_node(^"%Body"), 1)
		full_layer.visible = false
		window.visible = true
		pad.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		set_zoom(_zoom_before_full)
	full_view.scroll_horizontal = 0
	full_view.scroll_vertical = 0
	_sync()


var _zoom_before_full := 0.5


## Full screen zoom: 0 Fit, 1 = 1×, 2 = 2×, in SCREEN px per image px. The pad sits in the kit's UI
## frame (scaled by a whole ui_scale), so its zoom is the screen zoom / ui_scale: the kit scale is
## never applied to the picture on top of the screen zoom.
func set_full_zoom(step: int) -> void:
	step = clampi(step, 0, FULL_STEPS.size() - 1)
	var screen := fit_scale() if step == 0 else float(step)
	pad.zoom = screen / ui_scale_exact()
	var whole := is_equal_approx(screen, roundf(screen)) or is_equal_approx(1.0 / screen, roundf(1.0 / screen))
	pad.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel_art() or whole \
			else CanvasItem.TEXTURE_FILTER_LINEAR
	full_zoom_row.set_selected_no_signal(step)
	full_view.scroll_horizontal = 0
	full_view.scroll_vertical = 0


## Screen px per image px that shows the whole picture on the screen. Pixel-art game: a whole number
## or 1/n (sharp); HD game: any scale.
func fit_scale() -> float:
	if pad.image == null:
		return 1.0
	var screen := size * ui_scale_exact()  # Full rect in the kit's frame = the whole screen.
	var img := Vector2(pad.image.get_size())
	var f := minf(screen.x / img.x, screen.y / img.y)
	if not pixel_art():
		return f
	if f >= 1.0:
		return floorf(f + 0.0001)
	return 1.0 / ceilf(1.0 / f - 0.0001)


## Screen (canvas) px per kit px: the whole scale of the kit's UI frame above (1 without one).
func ui_scale() -> int:
	return maxi(1, roundi(get_global_transform().get_scale().y))


## Screen px per kit px, exact (a skin scales the kit continuously, rule 79; = ui_scale() in pixel).
func ui_scale_exact() -> float:
	var s := get_global_transform().get_scale().y
	return s if s > 1.0 and not is_equal_approx(s, roundf(s)) else float(ui_scale())


## The game is pixel art when its canvas textures default to Nearest.
static func pixel_art() -> bool:
	return int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter", 1)) == 0


## Image px per pen unit (Thin = 1 unit, Thick = 2): max(1, round(image height / base_height)).
func pen_unit() -> int:
	if pad.image == null:
		return 1
	var base := maxi(int(ProjectSettings.get_setting(SETTING_BASE_HEIGHT, BASE_HEIGHT)), 1)
	return maxi(1, roundi(float(pad.image.get_height()) / base))
var _zoom_parts: Array[Control] = []  # Spacer, divider, ½ · 1× · ⛶: normal mode only.


func _move(node: Node, to: Node, index := -1) -> void:
	if node.get_parent() != to:
		node.reparent(to, false)
	if index >= 0:
		to.move_child(node, index)


## The floating panel opens at the top-right of the screen (its home: double-click on the header
## brings it back there).
func _place_full_panel() -> void:
	full_panel.reset_size()
	var screen := size  # Full rect in the kit's frame: the screen in kit px.
	var at := Vector2(screen.x - full_panel.size.x - UIPalette.PAD_XXL, UIPalette.PAD_XXL).floor()
	full_panel.position = at
	full_panel.home = at


## The report as the dialog has it now (the BugReporter's contract).
func report() -> Dictionary:
	var who := ""
	if assign_pick.selected > 0 and assign_pick.selected - 1 < people.size():
		who = people[assign_pick.selected - 1]
	var tags: Array[String] = []
	for tag: String in tag_buttons:
		if (tag_buttons[tag] as UITextButton).button_pressed:
			tags.append(tag)
	return {
		kind = "idea" if kind_row.selected == 1 else "bug",
		title = title_field.text.strip_edges(),
		text = text_area.text.strip_edges(),
		assignee = who,
		tags = tags,
		image = pad.flattened() if attach_switch.button_pressed and pad.image else null,
	}


func submit() -> void:
	if title_field.text.strip_edges() == "":
		show_error("Write a short title first")
		title_field.grab_focus()
		return
	error_label.visible = false
	submitted.emit(report())


## A line in the dialog (the sink said no); the dialog stays open.
func show_error(text: String) -> void:
	error_label.text = text
	error_label.visible = true


## After sending: where it went. result = {ok, id, message, folder}: folder "" = the board (editor),
## else the folder in a build ("Saved in <folder>" + Open folder).
func show_done(result: Dictionary) -> void:
	set_full(false)
	_folder = str(result.get("folder", ""))
	var msg := str(result.get("message", ""))
	if _folder != "":
		done_text.text = "Saved in %s" % _folder + ("\n" + msg if msg != "" else "")
	else:
		done_text.text = msg if msg != "" else "Task created on the board"
	open_folder_button.visible = _folder != ""
	_show_done(true)
	close_button.grab_focus()


func close() -> void:
	set_full(false)
	modal.close()


func _show_done(on: bool) -> void:
	done_box.visible = on
	(get_node(^"%Columns") as Control).visible = not on
	footer.visible = not on


func _set_tool(i: int) -> void:
	pad.eraser = i == 1
	pad.stamp = i == 2
	tool_row.set_selected_no_signal(i)


## Stamp N = its line "N. " (with_stamp_line: never twice, in ascending order), the caret after it.
func _add_stamp_line(n: int) -> void:
	text_area.text = with_stamp_line(text_area.text, n)
	var row := stamp_line_index(text_area.text, n)
	text_area.set_caret_line(row)
	text_area.set_caret_column(text_area.get_line(row).length())


## `text` with the line "N. " for stamp `n`: none if a line "N." is already there (a stamp put back
## after being taken off); else among the numbered lines in ascending order (before the first bigger
## number), or at the end.
static func with_stamp_line(text: String, n: int) -> String:
	if stamp_line_index(text, n) >= 0:
		return text
	var lines := text.split("\n") if text != "" else PackedStringArray()
	var at := lines.size()
	for i in lines.size():
		var k := _line_number(lines[i])
		if k > n:
			at = i
			break
	if at == lines.size() and at > 0 and lines[at - 1].strip_edges() == "":
		lines[at - 1] = "%d. " % n  # The text ended in a blank line: the stamp's line takes it.
	else:
		lines.insert(at, "%d. " % n)
	return "\n".join(lines)


## The row of the line "N." in `text` (-1 = none).
static func stamp_line_index(text: String, n: int) -> int:
	var lines := text.split("\n")
	for i in lines.size():
		if _line_number(lines[i]) == n:
			return i
	return -1


## The number a line starts with as "N." (-1 = not a numbered line).
static func _line_number(line: String) -> int:
	var s := line.strip_edges(true, false)
	var dot := s.find(".")
	if dot <= 0 or not s.left(dot).is_valid_int():
		return -1
	return s.left(dot).to_int()


func _cancel() -> void:
	close()
	cancelled.emit()


## The picture (or "No screenshot"); drawing tools only with a screenshot that is attached.
func _sync() -> void:
	var has := pad.image != null
	no_shot.visible = not has  # The box stays (the layout never moves); the line says why it is empty.
	var on := has and attach_switch.button_pressed
	pad.editable = on
	pad.modulate.a = 1.0 if on else 0.35
	for c in tools.get_children():
		if c is BaseButton:
			(c as BaseButton).disabled = not on
		elif c is UIChoiceRow:
			(c as UIChoiceRow).disabled = not on
	zoom_row.disabled = not has
	full_button.disabled = not on
