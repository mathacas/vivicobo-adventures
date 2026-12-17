extends Control
## Keyboard / gamepad navigation of the Debug Kit's open windows (plan "Debug Kit overhaul", rule 66).
## A child of the kit's UI frame (KitUiFrame), so the hint bar scales with the kit.
##   Ctrl+Tab / gamepad View (Back, Select, Create): takes the NEXT open kit window (a visible
##     UIFloatPanel under a KitUiFrame, in screen order: left to right, then top to bottom) and
##     gives it a UIFocusCursor (the DS cursor: arrows / d-pad / stick move, A or Enter toggles,
##     left / right change a value, L1 / R1 the tabs). Pressed again: the next window.
##   Esc / B (the cursor's `back`), the window closing or folding: navigation ends.
## While it navigates the hint bar shows at the bottom centre (dark pill, prompt icons of the device
## in use: the skin's Kenney Input Prompts, else key names) and the game reads no input (the cursor
## counts in UIFocusCursor.active_count, like any menu). The mouse keeps working all the time.
## Never cites the game: only the kit and the DS. Preloaded by DebugKit, no class_name.

const KitUiFrame := preload("res://addons/gpc_debug_kit/kit_ui_frame.gd")
const NEXT_KEY := KEY_TAB  ## With Ctrl.
const NEXT_PAD := JOY_BUTTON_BACK
## Hint: [prompt file per device: keys, xbox, ps] + the English word (tools UI language).
const HINTS := [
	[["keyboard_arrows_all", "xbox_dpad", "playstation_dpad"], "Move"],
	[["keyboard_enter", "xbox_button_a", "playstation_button_cross"], "Select"],
	[["keyboard_escape", "xbox_button_b", "playstation_button_circle"], "Done"],
	[["keyboard_ctrl+keyboard_tab", "xbox_button_view", "playstation5_button_create"], "Next window"],
]
## Key names when the skin has no prompt icons (pixel).
const KEY_NAMES := ["Arrows", "Enter", "Esc", "Ctrl+Tab"]
const PAD_NAMES := ["D-pad", "A", "B", "View"]
const DIRS := {0: "kbm", 1: "xbox", 2: "ps"}
## Hint bar: height of a prompt icon and the gap to the screen bottom (kit px).
const ICON := 12
const BOTTOM := 8

enum Device { KEYS, XBOX, PS }

## The window being navigated (null = none).
var window: UIFloatPanel
var cursor: UIFocusCursor
var hint: PanelContainer
var device := Device.KEYS
var _hint_row: HBoxContainer


func _init() -> void:
	name = "KitNav"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	cursor = UIFocusCursor.new()
	cursor.name = "Cursor"
	add_child(cursor)
	cursor.back.connect(stop)
	hint = PanelContainer.new()
	hint.name = "Hint"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.1, 0.18, 0.86)
	box.set_corner_radius_all(int(UISkin.flat.call(&"tok", &"radius_chip", 6)) if UISkin.flat else 0)
	box.content_margin_left = 7
	box.content_margin_right = 7
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	hint.add_theme_stylebox_override(&"panel", box)
	_hint_row = HBoxContainer.new()
	_hint_row.add_theme_constant_override(&"separation", 8)
	hint.add_child(_hint_row)
	hint.visible = false
	add_child(hint)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var pad := _pad_device(event.device)
		if pad != device and (event is InputEventJoypadButton or absf((event as InputEventJoypadMotion).axis_value) > 0.5):
			device = pad
			_fill_hint()
	elif event is InputEventKey and device != Device.KEYS:
		device = Device.KEYS
		_fill_hint()
	if not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	var jb := event as InputEventJoypadButton
	if (key and key.keycode == NEXT_KEY and key.ctrl_pressed) or (jb and jb.button_index == NEXT_PAD):
		if next():
			get_viewport().set_input_as_handled()


## The open kit windows, in screen order.
func windows() -> Array[UIFloatPanel]:
	var out: Array[UIFloatPanel] = []
	for n: Node in get_tree().root.find_children("*", "UIFloatPanel", true, false):
		var p := n as UIFloatPanel
		if p and p.is_visible_in_tree() and not p.get(&"collapsed") and _under_frame(p):
			out.append(p)
	out.sort_custom(func(a: UIFloatPanel, b: UIFloatPanel) -> bool:
		var pa := a.global_position
		var pb := b.global_position
		return pa.x < pb.x if not is_equal_approx(pa.x, pb.x) else pa.y < pb.y)
	return out


## Navigates the next open window (the first one when none). False = no window is open.
func next() -> bool:
	var list := windows()
	if list.is_empty():
		stop()
		return false
	var i := list.find(window)
	start(list[(i + 1) % list.size()])
	return true


## Navigates `w` (its content gets the cursor).
func start(w: UIFloatPanel) -> void:
	_release()
	window = w
	window.visibility_changed.connect(_on_window_gone)
	cursor.scope = w.content() if w.content() else w
	cursor.active = true
	cursor.refresh()
	_fill_hint()
	hint.visible = true


## Ends navigation (the window stays open).
func stop() -> void:
	_release()
	cursor.active = false
	hint.visible = false


func is_navigating() -> bool:
	return window != null


func _release() -> void:
	if window and is_instance_valid(window) and window.visibility_changed.is_connected(_on_window_gone):
		window.visibility_changed.disconnect(_on_window_gone)
	window = null


func _on_window_gone() -> void:
	if window and not window.is_visible_in_tree():
		stop()


func _process(_delta: float) -> void:
	if window and is_instance_valid(window) and window.get(&"collapsed"):
		stop()
	if hint.visible:
		var s := hint.get_combined_minimum_size()
		hint.size = s
		hint.position = Vector2(floorf((size.x - s.x) / 2.0), size.y - s.y - BOTTOM)


func _under_frame(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		var s: Script = p.get_script()
		if s and s.resource_path.ends_with("/kit_ui_frame.gd"):
			return true
		p = p.get_parent()
	return false


static func _pad_device(id: int) -> Device:
	var n := Input.get_joy_name(id).to_lower()
	for word in ["playstation", "dualsense", "dualshock", "ps4", "ps5", "sony"]:
		if n.contains(word):
			return Device.PS
	return Device.XBOX


## The hint bar's prompts for the device in use: the skin's icons, else key / button names.
func _fill_hint() -> void:
	if _hint_row == null:
		return
	for c in _hint_row.get_children():
		c.queue_free()
	var flat: Object = UISkin.flat
	var k := maxf(KitUiFrame.scale_above_exact(self), 1.0)
	for i in HINTS.size():
		var item := HBoxContainer.new()
		item.add_theme_constant_override(&"separation", 3)
		var icons: Array[Texture2D] = []
		if flat and flat.has_method(&"prompt_dir"):
			for file in String(HINTS[i][0][device]).split("+"):  # "keyboard_ctrl+keyboard_tab" = two keys.
				var t: Texture2D = flat.call(&"texture_file", String(flat.call(&"prompt_dir")).path_join(DIRS[device]).path_join(file + ".svg"), roundi(ICON * k))
				if t:
					icons.append(t)
		for tex in icons:
			var r := TextureRect.new()
			r.texture = tex
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			r.custom_minimum_size = Vector2(ICON * tex.get_width() / float(tex.get_height()), ICON)
			item.add_child(r)
		if icons.is_empty():
			var keyname := Label.new()
			keyname.text = (KEY_NAMES if device == Device.KEYS else PAD_NAMES)[i]
			keyname.add_theme_color_override(&"font_color", Color(1, 0.78, 0.4))
			item.add_child(keyname)
		var word := Label.new()
		word.text = HINTS[i][1]
		word.add_theme_color_override(&"font_color", Color.WHITE)
		word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(word)
		_hint_row.add_child(item)
