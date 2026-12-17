class_name UISkinFlatIcon
extends Texture2D
## A theme icon drawn by the flat skin (rule 79): UISkinTokens.activate() puts one in place of each
## UISkinTexture of the kit theme (CheckBox / PopupMenu check and radio marks, slider grabbers, the
## dropdown arrow), so no pixel-art icon is left. Same size as the pixel icon (the layout is
## unchanged); drawn as vectors by UISkin.flat at any scale.

## The skin piece it draws ("checkbox_on", "radio_off_disabled", "grabber_hover"...).
var piece := ""
var _size := Vector2.ONE


## `source_piece`: the pixel texture's piece; `slot`: the theme icon name (checked, unchecked,
## radio_checked_disabled...), which decides the marked / disabled state of a check or radio.
static func make(source_piece: String, slot: String, icon_size: Vector2) -> UISkinFlatIcon:
	var t := UISkinFlatIcon.new()
	t._size = icon_size.max(Vector2.ONE)
	t.piece = source_piece
	if source_piece.begins_with("checkbox_") or source_piece.begins_with("radio_"):
		var kind := "radio" if slot.contains("radio") or source_piece.begins_with("radio_") else "checkbox"
		var on := slot.contains("checked") and not slot.contains("unchecked")
		t.piece = kind + ("_on" if on else "_off") + ("_disabled" if slot.ends_with("_disabled") else "")
	return t


func _get_width() -> int:
	return int(_size.x)


func _get_height() -> int:
	return int(_size.y)


func _has_alpha() -> bool:
	return true


func _is_pixel_opaque(_x: int, _y: int) -> bool:
	return true


func _draw(to_canvas_item: RID, pos: Vector2, _modulate: Color, _transpose: bool) -> void:
	_paint(to_canvas_item, Rect2(pos, _size))


func _draw_rect(to_canvas_item: RID, rect: Rect2, _tile: bool, _modulate: Color, _transpose: bool) -> void:
	_paint(to_canvas_item, rect)


func _draw_rect_region(to_canvas_item: RID, rect: Rect2, _src: Rect2, _modulate: Color, _transpose: bool,
		_clip_uv: bool) -> void:
	_paint(to_canvas_item, rect)


func _paint(ci: RID, rect: Rect2) -> void:
	if UISkin.flat:
		UISkin.flat.call(&"draw_piece", ci, piece, rect.abs(), Color.WHITE)
