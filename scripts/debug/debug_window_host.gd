class_name DebugWindowHost
extends CanvasLayer
## Stand-in host for one Debug Kit window while the kit has no menu bar / window host yet (gpc_debug_kit:
## "the menu bar and the window host come later"). Same approach as Vivicos Tennis' tuning host: the root
## is the kit's UI frame (KitUiFrame: the kit's scale and the active skin's theme, so rows and sliders
## are the kit's size, not tiny), a panel docked on the right with the DS window header, the window
## scene inside. F2 (or `toggle()`) shows / hides it; opening frees the mouse, closing puts it back.
## The window is also in data/debug/windows.tres, for when the kit hosts it.

const TOGGLE_KEY := KEY_F2
const LAYER := 110  ## above the Debug Kit (100), below the modals (128)
const KitUiFrame := preload("res://addons/gpc_debug_kit/kit_ui_frame.gd")
const PANEL_SHARE := 0.4   ## of the screen width
const PANEL_MIN_PX := 560.0  ## screen px
const MARGIN := 4            ## DS base px from the screen edges

@export var window_scene: PackedScene
@export var title := "Debug"

var root: Control
var panel: PanelContainer
var window: Control
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = KitUiFrame.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.configure()
	if root.theme == null:
		var kit_root := get_node_or_null(^"/root/DebugKit/Root") as Control
		if kit_root:
			root.theme = kit_root.theme
	add_child(root)
	panel = PanelContainer.new()
	panel.theme_type_variation = &"UIPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	panel.add_child(box)
	var header := UIWindowHeader.new()
	header.title = title
	header.debug = true
	header.close_pressed.connect(hide_window)
	box.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	if window_scene:
		window = window_scene.instantiate()
		window.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(window)
	panel.visible = false
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	root.fit()
	var s: float = root.ui_scale_exact
	var w := floorf(minf(maxf(root.size.x * PANEL_SHARE, PANEL_MIN_PX / s), root.size.x))
	panel.offset_left = -w - MARGIN
	panel.offset_right = -MARGIN
	panel.offset_top = MARGIN
	panel.offset_bottom = -MARGIN


func is_open() -> bool:
	return panel.visible


func toggle() -> void:
	if panel.visible:
		hide_window()
	else:
		show_window()


func show_window() -> void:
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel.visible = true
	if window and window.has_method(&"_sync"):
		window.call(&"_sync")  # pull the live values in
	_fit()


func hide_window() -> void:
	panel.visible = false
	Input.mouse_mode = _mouse_before


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == TOGGLE_KEY:
		toggle()
		get_viewport().set_input_as_handled()
