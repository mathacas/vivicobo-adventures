@tool
class_name UIFloatShadow
extends Node2D
## The "floating" shadow (docs/design-system.md, "Movimento"): a hard copy of the panel's shape,
## flat UIPalette.FLOAT_SHADOW (Paleta Vivi black), `offset` px down, drawn BEHIND the panel. It says "this is on top" where a
## dark veil would hide the game (the on-screen keyboard). Moves with the panel (offset
## transform included). Theme type `UIFloatShadow`: color `shadow_color`, constant `offset`.
## Use: `UIFloatShadow.attach(panel)`. A Node2D: containers never place it, and it follows the
## panel's offset transform (the motion).

const SHADER := preload("res://assets/shaders/ui/ui_silhouette.gdshader")
## Kept for old callers; the fallback is read from UIPalette.FLOAT_SHADOW when drawing (a skin
## activated after this script loaded still counts).
static var DEFAULT_COLOR := UIPalette.FLOAT_SHADOW
const DEFAULT_OFFSET := 3

static var _material: ShaderMaterial


## Adds a shadow behind `panel` (once) and returns it.
static func attach(panel: Control) -> UIFloatShadow:
	for c in panel.get_children(true):
		if c is UIFloatShadow:
			return c
	var s := UIFloatShadow.new()
	panel.add_child(s, false, Node.INTERNAL_MODE_FRONT)
	return s


## The ONE shared silhouette material (color from the theme of the first shadow drawn).
static func shared_material(color: Color) -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	_material.set_shader_parameter(&"shadow_color", color)
	return _material


func _init() -> void:
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	material = shared_material(shadow_color())
	var p := _panel()
	if p:
		p.resized.connect(_fit)
		p.draw.connect(queue_redraw)
	_fit()


func _panel() -> Control:
	return get_parent() as Control


func shadow_color() -> Color:
	var p := _panel()
	if p and p.has_theme_color(&"shadow_color", &"UIFloatShadow"):
		return p.get_theme_color(&"shadow_color", &"UIFloatShadow")
	return UIPalette.FLOAT_SHADOW


## Pixels down (whole).
func offset_px() -> int:
	var p := _panel()
	if p and p.has_theme_constant(&"offset", &"UIFloatShadow"):
		return p.get_theme_constant(&"offset", &"UIFloatShadow")
	return DEFAULT_OFFSET


func _fit() -> void:
	position = Vector2(0, offset_px())
	queue_redraw()


## The parent's silhouette: a UIGroupPanel's tab + panel, else its "panel" style box.
func _draw() -> void:
	var p := _panel()
	if p == null:
		return
	var size := p.size
	var g := p as UIGroupPanel
	if g and g.resolved_look() == UIGroupPanel.Look.TAB:
		var tab_h := UIGroupTab.TAB_HEIGHT
		if not g.collapsed:
			UISkin.draw_nine(self, "panel", Rect2(0, tab_h, size.x, size.y - tab_h))
		_draw_tab_shape(g)
		return
	var box := p.get_theme_stylebox(&"panel")
	if box:
		draw_style_box(box, Rect2(Vector2.ZERO, size))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


## The tab's shape only (its piece; the title is inside it anyway).
func _draw_tab_shape(g: UIGroupPanel) -> void:
	var s := UIGroupTab.tab_size(g, g.title)
	UISkin.draw_nine(self, "tab", Rect2(Vector2.ZERO, s + Vector2(0, UISkin.margins("panel").y * UISkin.SCALE)))
