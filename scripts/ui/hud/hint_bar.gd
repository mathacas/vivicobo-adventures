class_name HintBar
extends PanelContainer
## Controls hint at the bottom: button icons + action names, for keyboard/mouse, Xbox-style pads or
## PlayStation pads. Bindings shown here mirror GameInput.

enum Device { KEYS, XBOX, PS }

const ICON_PATH := "res://assets/ui/prompts/%s.svg"
const ICON := 36.0

## Show the "Escanear" entry.
var has_scan := false:
	set(value):
		if value != has_scan:
			has_scan = value
			_rebuild()
var device := Device.KEYS
var _ds4 := false  ## DualShock 4: "share" instead of "create"
var _row: BoxContainer


func _init() -> void:
	name = "HintBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", HudStyle.box(Color(HudStyle.NIGHT, 0.72), 999, 24, 6))
	_row = HudStyle.stack(false, 26)
	add_child(_row)
	_rebuild()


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
			[["keyboard_space"], "Pano (segurar)"], [["keyboard_f"], "Escanear (segurar)"], [["keyboard_g"], "Sonar"],
			[["keyboard_shift"], "Correr (segurar)"], [["keyboard_tab"], "Produtos"],
			[["keyboard_q", "keyboard_e", "mouse_scroll"], "Zoom"], [["keyboard_r"], "Sujar de novo"],
			[["keyboard_c", "keyboard_v"], "Rádio"]]  # skin: pad L3 only (human)
	elif ps:
		out = [[["playstation_stick_l"], "Andar"],
			[["playstation_button_circle", "playstation_trigger_r2"], "Pano (segurar)"],
			[["playstation_button_triangle"], "Escanear (segurar)"], [["playstation_dpad_up"], "Sonar"],
			[["playstation_trigger_r1"], "Correr (segurar)"], [["playstation_trigger_l1"], "Produtos"],
			[["playstation_stick_r_vertical"], "Zoom"],
			[["playstation4_button_share" if _ds4 else "playstation5_button_create"], "Sujar de novo"],
			[["playstation_button_l3"], "Cor do robô"], [["playstation_dpad_horizontal"], "Rádio"]]
	else:
		out = [[["xbox_stick_l"], "Andar"], [["xbox_button_b", "xbox_rt"], "Pano (segurar)"],
			[["xbox_button_y"], "Escanear (segurar)"], [["xbox_dpad_up"], "Sonar"], [["xbox_rb"], "Correr (segurar)"], [["xbox_lb"], "Produtos"],
			[["xbox_stick_r_vertical"], "Zoom"],
			[["xbox_button_view"], "Sujar de novo"], [["xbox_stick_l_press"], "Cor do robô"],
			[["xbox_dpad_horizontal"], "Rádio"]]
	if not has_scan:
		out.remove_at(2)
	return out


func _rebuild() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	for entry: Array in _entries():
		var group := HudStyle.stack(false, 2)
		for icon_name: String in entry[0]:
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
		_row.add_child(group)
	offset_left = 0.0  # Zero width at the centre anchor: the minimum size grows it both ways.
	offset_right = 0.0
