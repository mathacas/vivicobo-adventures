class_name DebugWindowEntry
extends Resource
## One debug window of the Debug Kit (docs/arquitetura.md, rule 66): a line in the catalog
## (`DebugWindowCatalog`, data/debug/windows.tres). The menu bar builds its categories from these
## lines and instances `scene` only when the window opens. The scene is just the content: the kit
## wraps it in a UIFloatPanel + UIWindowHeader. A content root with `debug_saved()` gets the
## Default / Revert / Save bar (rule 52).

## Unique id (snake_case). Also the key of the window's per-machine state (user://debug_kit.cfg).
@export var id: StringName
## Menu category (the top bar button that holds this window).
@export var category := ""
## Window title (tool text: English).
@export var title := ""
## The window content. Empty = still lives inside the old HUD menu (see `legacy_node`).
@export var scene: PackedScene
## Order inside the bar (categories and windows, smaller first).
@export var order := 0
## UIWindowHeader variant the kit puts around the content.
@export var header_variant: StringName = &"debug"
## Migration aid (plan K4): path of the node in scenes/ui/hud.tscn that still holds this window
## while it has no `scene`. Empty once the window moved out of the HUD.
@export var legacy_node := ""


## The window can be opened by the kit (it has its own content scene).
func is_ready() -> bool:
	return scene != null
