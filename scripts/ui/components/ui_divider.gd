@tool
class_name UIDivider
extends Control
## Line between controls. Look: the "divider" piece of the UI skin sheet (1 art px thick).
##   horizontal = false: vertical line inside a row (stretched to the row's height).
##   horizontal = true: horizontal line between rows of a VBox (stretched to the width). It uses
##   the color of the middle of the same piece (no rotated sprite), with `inset` px free at the
##   ends.

## Tint over the sprite (white = as drawn).
@export var tint := Color.WHITE:
	set(value):
		tint = value
		queue_redraw()
## Lying down: a line across, between the rows of a VBox.
@export var horizontal := false:
	set(value):
		horizontal = value
		update_minimum_size()
		queue_redraw()
## Horizontal only: free space at each end of the line (base px).
@export_range(0, 16, 1) var inset := UIPalette.SPACE_M:
	set(value):
		inset = value
		queue_redraw()
## Horizontal only: empty space above and below the line (base px), so groups breathe.
@export_range(0, 16, 1) var margin := UIPalette.PAD_S:
	set(value):
		margin = value
		update_minimum_size()
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	UISkin.watch(self)


func _get_minimum_size() -> Vector2:
	var thick := UISkin.size_of("divider").x
	if horizontal:
		return Vector2(0, thick + margin * 2)
	return Vector2(thick, 0)


func _draw() -> void:
	var thick := UISkin.size_of("divider").x
	if not horizontal:
		UISkin.draw_nine(self, "divider", Rect2(floorf((size.x - thick) / 2.0), 0, thick, size.y), tint)
		return
	if UISkin.flat:  # A skin (rule 79): the same skin line as the vertical one, lying down.
		var hy := floorf((size.y - thick) / 2.0)
		if size.x - inset * 2 > 0:
			UISkin.draw_nine(self, "divider", Rect2(inset, hy, size.x - inset * 2, thick), tint)
		return
	# One art pixel from the middle of the (vertical) piece, stretched along the width.
	var tex := UISkin.sheet()
	if tex == null:
		return
	var art := UISkin.art("divider")
	var src := Rect2(art.position.x, art.position.y + art.size.y / 2, 1, 1)
	var y := floorf((size.y - thick) / 2.0)
	var w := size.x - inset * 2
	if w > 0:
		draw_texture_rect_region(tex, Rect2(inset, y, w, thick), src, tint)
