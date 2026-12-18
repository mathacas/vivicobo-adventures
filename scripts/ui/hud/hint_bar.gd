class_name HintBar
extends HBoxContainer
## Controls hint at the bottom: button icons + action names, for keyboard/mouse, Xbox-style pads or
## PlayStation pads. Bindings shown here mirror GameInput. Two pills (human): the robot's essential
## controls, and a separate small one for the radio. Debug-only actions (sujar de novo, skin) are not listed.

enum Device { KEYS, XBOX, PS }

const ICON_PATH := "res://assets/ui/prompts/%s.svg"
const ICON := 36.0


## A generic keycap (rounded key + the letter) for any key missing from the prompt set (no download needed).
class KeyCap extends Control:
	var letter := ""

	func _init(l: String) -> void:
		letter = l
		custom_minimum_size = Vector2(ICON, ICON)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		draw_style_box(HudStyle.box(HudStyle.INK_SOFT, 8), Rect2(r.position + Vector2(0, 3), r.size))  # the key's lower edge
		draw_style_box(HudStyle.box(HudStyle.PAPER, 8), Rect2(r.position, r.size - Vector2(0, 3)))
		var fs := 22
		var w := HudStyle.TITLE_FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(HudStyle.TITLE_FONT, Vector2((size.x - w) * 0.5, size.y * 0.5 + 7.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HudStyle.INK)

## Show the "Escanear" entry.
var has_scan := false:
	set(value):
		if value != has_scan:
			has_scan = value
			_rebuild()
## Standing at the dock: the triangle opens the customization screen instead of scanning.
var at_base := false:
	set(value):
		if value != at_base:
			at_base = value
			_rebuild()
## The tool in hand: the circle and square entries read its two actions (DirtKinds.ACTIONS).
var product := &"agua":
	set(value):
		if value != product:
			product = value
			_rebuild()
## An active contract: the pad hint gains "Contrato" (L3). (No keyboard glyph for K yet: a new icon needs the human's ok.)
var has_contract := false:
	set(value):
		if value != has_contract:
			has_contract = value
			_rebuild()
var device := Device.KEYS
var _ds4 := false  ## DualShock 4: "share" instead of "create"
var _row: BoxContainer
var _radio_row: BoxContainer


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		_rebuild()  # now the viewport is known: wrap when needed
		get_viewport().size_changed.connect(_rebuild)


func _init() -> void:
	name = "HintBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 14)
	_row = _pill()
	_radio_row = _pill()
	_rebuild()


func _pill() -> BoxContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override(&"panel", HudStyle.box(Color(HudStyle.NIGHT, 0.72), 999, 24, 6))
	var lines := HudStyle.stack(true, 4)  # one line normally; a second one only when a single line would not fit
	p.add_child(lines)
	var row := HudStyle.stack(false, 26)
	lines.add_child(row)
	var row2 := HudStyle.stack(false, 26)
	row2.visible = false
	lines.add_child(row2)
	row.set_meta(&"row2", row2)
	add_child(p)
	return row


func use_keys() -> void:
	_set_device(Device.KEYS, false)


## Pick the glyphs from the pad's name.
func use_pad(joy: int) -> void:
	var pad := Input.get_joy_name(joy).to_lower()
	var ps := false
	if not pad.contains("xbox"):
		for key: String in ["dualsense", "dualshock", "playstation", "sony", "ps4", "ps5", "ps3"]:
			ps = ps or pad.contains(key)
	_set_device(Device.PS if ps else Device.XBOX, pad.contains("ps4") or pad.contains("dualshock"))


func _set_device(value: Device, ds4: bool) -> void:
	if value == device and ds4 == _ds4:
		return
	device = value
	_ds4 = ds4
	_rebuild()


## [icon names, action name], in display order.
func _entries() -> Array:
	var keys := device == Device.KEYS
	var ps := device == Device.PS
	var out: Array = []
	if keys:
		out = [[["keyboard_w", "keyboard_a", "keyboard_s", "keyboard_d"], "Andar"],
			[["keyboard_space"], "Limpar"], [["keyboard_x"], "Esfregar"], [["keyboard_j"], "Ação"],
			[["keyboard_f"], "Escanear"],
			[["keyboard_shift"], "Correr"], [["keyboard_tab"], "Produtos"]]
	elif ps:
		out = [[["playstation_stick_l"], "Andar"],
			[["playstation_button_circle", "playstation_trigger_r2"], "Limpar"],
			[["playstation_button_square"], "Esfregar"], [["playstation_button_cross"], "Ação"],
			[["playstation_button_triangle"], "Escanear"],
			[["playstation_trigger_r1"], "Correr"], [["playstation_trigger_l1"], "Produtos"]]
	else:
		out = [[["xbox_stick_l"], "Andar"], [["xbox_button_b", "xbox_rt"], "Limpar"],
			[["xbox_button_x"], "Esfregar"], [["xbox_button_a"], "Ação"],
			[["xbox_button_y"], "Escanear"], [["xbox_rb"], "Correr"], [["xbox_lb"], "Produtos"]]
	if false and GameInput.RIGHT_STICK_TURNS_ROBOT:  # the camera / turn items are not main actions: off the bar
		# control experiment: the right stick (Q/E) turns the robot; L2 (Ctrl) + it = the camera (turn + zoom)
		var cam: Array = [["keyboard_ctrl", "keyboard_q", "keyboard_e"], "Câmera"] if keys else ([["playstation_trigger_l2", "playstation_stick_r"], "Câmera"] if ps else [["xbox_lt", "xbox_stick_r"], "Câmera"])
		var at := -1
		for i in out.size():
			if out[i][1] == "Girar":
				out[i][1] = "Virar"
				at = i
		if not keys:
			out = out.filter(func(e: Array) -> bool: return e[1] != "Zoom")  # the pad zooms in the camera mode
		out.insert(at + 1 if at >= 0 else out.size(), cam)
	var acts: Array = DirtKinds.ACTIONS.get(product, ["Limpar", "Esfregar"])
	for e: Array in out:
		if e[1] == "Limpar":
			e[1] = acts[0]
		elif e[1] == "Esfregar":
			e[1] = acts[1]
	out = out.filter(func(e: Array) -> bool: return e[1] != "")  # no second action (Secador)
	if at_base:
		for e: Array in out:
			if e[1] == "Escanear":
				e[1] = "Base"
				e[0] = [["keyboard_t"] if keys else (["playstation_button_triangle"] if ps else ["xbox_button_y"])][0]
	if not has_scan:
		out = out.filter(func(e: Array) -> bool: return e[1] != "Escanear")
	if has_contract:
		out.append([["keyboard_k"] if keys else ["playstation_stick_l" if ps else "xbox_stick_l_press"], "Contrato"])
	return out


## The radio pill: change station.
func _radio_entries() -> Array:
	return []  # the radio and the camera are not main actions (human): the bar shows the essentials only


func _rebuild() -> void:
	_fill(_row, _entries())
	_fill(_radio_row, _radio_entries())


## One line if it fits inside the SAFE margins, else the entries split over two lines.
func _wrap(row: BoxContainer) -> void:
	var row2: BoxContainer = row.get_meta(&"row2")
	for c in row2.get_children():  # back to one line, then measure
		row2.remove_child(c)
		row.add_child(c)
	row2.visible = false
	if not is_inside_tree() or row.get_child_count() < 2:
		return
	var avail := get_viewport().get_visible_rect().size.x - HudStyle.SAFE * 2.0 - 48.0 - 14.0  # pill padding, bar gap
	var width := 26.0 * (row.get_child_count() - 1)
	for c: Control in row.get_children():
		width += c.get_combined_minimum_size().x
	if width <= avail:
		return
	var half := ceili(row.get_child_count() / 2.0)
	while row.get_child_count() > half:
		var c := row.get_child(row.get_child_count() - 1)
		row.remove_child(c)
		row2.add_child(c)
		row2.move_child(c, 0)
	row2.visible = true


func _fill(row: BoxContainer, entries: Array) -> void:
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	for c in (row.get_meta(&"row2") as Node).get_children():
		(row.get_meta(&"row2") as Node).remove_child(c)
		c.queue_free()
	row.get_parent().get_parent().visible = not entries.is_empty()  # the pill (row -> lines -> pill): never an empty one
	for entry: Array in entries:
		var group := HudStyle.stack(false, 2)
		for icon_name: String in entry[0]:
			if not ResourceLoader.exists(ICON_PATH % icon_name) and icon_name.begins_with("keyboard_"):
				group.add_child(KeyCap.new(icon_name.trim_prefix("keyboard_").to_upper()))  # a key the prompt set lacks: drawn in code
				continue
			var icon := TextureRect.new()
			icon.texture = load(ICON_PATH % icon_name)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			icon.custom_minimum_size = Vector2(ICON, ICON)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			group.add_child(icon)
		var label := HudStyle.body(entry[1], 19, Color.WHITE)
		group.add_child(label)
		row.add_child(group)
	_wrap(row)
	offset_left = 0.0  # Zero width at the centre anchor: the minimum size grows it both ways.
	offset_right = 0.0
