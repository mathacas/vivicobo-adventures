class_name LayoutTunable
extends Node
## Makes a HUD piece tunable (docs/arquitetura.md, rule 67): a child node of the piece. It shows up
## by itself in the "HUD Layout" window with anchor, X / Y (-/+), padding per side and guides.
## The fields are found BY NAME on the target: `anchor_point` (0..8), `anchor_offset` (Vector2i),
## `pad_left`, `pad_right`, `pad_top`, `pad_bottom`, and the on / off ones in BOOL_FIELDS
## (`open_near_anchor`: where the Debug Panel's windows open). Fields the target lacks are skipped.
## Whole px.
##   Piece (Control)
##     LayoutTunable  id = &"save_indicator", title = "Save indicator", parent_id = &""
## stored = true: DebugKit.layout keeps the values in data/debug/hud_layout.cfg (factory = the
## scene). stored = false: the piece already has an owner that saves them (clock, minimap...);
## the tunable only exposes the fields and the guides.
## Safe zone (rule 67 amendment): a top-level stored piece with `respect_safe` places itself inside
## `anchor_rect()` (the screen shrunk by UIPalette.safe_margin); the piece listens to
## `placement_changed` and places again.

## The rect the piece anchors in changed (respect_safe toggled, the safe margin changed).
signal placement_changed

## The field names a target may have (in window order).
const FIELDS: Array[StringName] = [&"anchor_point", &"anchor_offset", &"pad_left", &"pad_right", &"pad_top", &"pad_bottom",
		&"open_near_anchor"]
## The fields that are on / off (saved and written as bool; the window shows a switch).
const BOOL_FIELDS: Array[StringName] = [&"open_near_anchor"]
## The tunable's own saved key (stored pieces only).
const RESPECT_SAFE := "respect_safe"
const _KitUiFrame := preload("res://addons/gpc_debug_kit/kit_ui_frame.gd")

## Unique id of the piece (snake_case; the section in hud_layout.cfg).
@export var id: StringName
## Name in the HUD Layout tree (tool text: English).
@export var title := ""
## The piece this one sits on (the tree: minimap > clock, party_heads, zoom). Empty = top level.
@export var parent_id: StringName
## The Control that has the fields. Empty = the parent node.
@export var target: Control
## The values live in data/debug/hud_layout.cfg (DebugKit.layout). Off = its own owner saves them.
@export var stored := true
## Place inside the screen's safe zone (UIPalette.safe_margin). Only for a top-level stored piece;
## saved with its layout.
@export var respect_safe := true:
	set(value):
		if value == respect_safe:
			return
		respect_safe = value
		placement_changed.emit()
## Order in the HUD Layout list (smaller first; equal = the order they registered).
@export var order := 0

## Guides of this piece on (per machine, drawn by the kit's guides; never saved in the game files).
var guides_on := false
## The piece is showing its layout preview (rule 67 amendment; never saved, never in read/write).
var preview_on := false


func _ready() -> void:
	if target == null:
		target = get_parent() as Control
	_register()


## Back in the tree after leaving (reparented, a hidden branch put back): registers again.
func _enter_tree() -> void:
	if is_node_ready():
		_register()


func _exit_tree() -> void:
	set_preview(false)  # Never left on: the preview goes before the piece leaves the list.
	var kit := get_node_or_null(^"/root/DebugKit")
	if kit and kit.get(&"layout"):
		kit.layout.unregister(self)


func _register() -> void:
	if Engine.is_editor_hint():
		return
	var kit := get_node_or_null(^"/root/DebugKit")
	if kit and kit.get(&"layout"):
		kit.layout.register(self)


## The fields the target really has.
func fields() -> Array[StringName]:
	var out: Array[StringName] = []
	if target == null:
		return out
	for f: StringName in FIELDS:
		if f in target:
			out.append(f)
	return out


## The target knows how to show itself for the layout (`layout_preview(on: bool)`, found by name).
func has_preview() -> bool:
	return target != null and target.has_method(&"layout_preview")


## Turns the target's preview on or off (only visual: the piece draws itself, nothing is asked of
## another system). One at a time: turning one on turns the others off (DebugKit.layout).
func set_preview(on: bool) -> void:
	if not has_preview() or on == preview_on:
		return
	if on:
		var kit := get_node_or_null(^"/root/DebugKit")
		if kit and kit.get(&"layout"):
			kit.layout.stop_previews(self)
	preview_on = on
	target.call(&"layout_preview", on)


## The safe zone option applies to this piece (stored and top level).
func has_safe_option() -> bool:
	return stored and parent_id == &""


## Current values {field: value} (only the fields the target has; respect_safe when it applies).
func read() -> Dictionary:
	var d := {}
	for f: StringName in fields():
		d[String(f)] = target.get(f)
	if has_safe_option():
		d[RESPECT_SAFE] = respect_safe
	return d


## Applies values (unknown or missing keys are skipped). Whole px: anchor_offset as Vector2i,
## the rest as int; respect_safe and BOOL_FIELDS as bool.
func write(d: Dictionary) -> void:
	if has_safe_option() and d.has(RESPECT_SAFE):
		respect_safe = bool(d[RESPECT_SAFE])
	for f: StringName in fields():
		var key := String(f)
		if not d.has(key):
			continue
		var v: Variant = d[key]
		if f in BOOL_FIELDS:
			if v is bool or v is int:
				target.set(f, bool(v))
		elif f == &"anchor_offset":
			if v is Vector2 or v is Vector2i:
				target.set(f, Vector2i(v))
		elif v is int or v is float:
			target.set(f, int(v))


## The rect the piece anchors in (base px, whole): the visible screen, shrunk by
## UIPalette.safe_margin on every side when respect_safe applies. Inside the Debug Kit's UI frame
## (whole-number scale in an HD game, plan R.6) the screen is measured in kit px.
func anchor_rect() -> Rect2i:
	var r := Rect2i(Vector2i.ZERO, Vector2i(
			int(ProjectSettings.get_setting("display/window/size/viewport_width", 640)),
			int(ProjectSettings.get_setting("display/window/size/viewport_height", 360))))
	if is_inside_tree():
		var v := get_viewport().get_visible_rect()
		var k := _KitUiFrame.scale_above_exact(target if target else get_parent())
		if k > 1.0:  # Whole in pixel; continuous under a skin (rule 79).
			r = Rect2i(Vector2i((v.position / k).round()), Vector2i((v.size / k).floor()))
		else:
			r = Rect2i(Vector2i(v.position.round()), Vector2i(v.size.round()))
	if has_safe_option() and respect_safe:
		r = r.grow(-UIPalette.safe_margin)
	return r
