@tool
class_name UISkinTexture
extends ImageTexture
## One piece of the UI skin sheet (UISkin) as a texture, already scaled up (2x) so it can be used
## where Godot wants an icon (slider knob, dropdown arrow, list check mark...). Rebuilt from the
## sheet every time it loads (and when the sheet is reimported in the editor): the pixels are
## never saved here.

@export var piece := "arrow_down":
	set(value):
		piece = value
		_rebuild()
@export_range(1, 6) var pixel_scale := UISkin.SCALE:
	set(value):
		pixel_scale = value
		_rebuild()

var _watching: Texture2D


func _init() -> void:
	_rebuild.call_deferred()


## The image comes from the sheet: don't store it in the .tres.
func _validate_property(property: Dictionary) -> void:
	if property.name == "image":
		property.usage = PROPERTY_USAGE_NONE


func _rebuild() -> void:
	var sheet := UISkin.sheet()
	if sheet == null or not UISkin.PIECES.has(piece):
		return
	if Engine.is_editor_hint() and _watching != sheet:
		_watching = sheet
		sheet.changed.connect(_rebuild)
	var src := sheet.get_image()
	if src == null:
		return
	if src.is_compressed():
		src.decompress()
	var img := src.get_region(UISkin.art(piece))  # Fixed-size icon: the art box only.
	img.resize(img.get_width() * pixel_scale, img.get_height() * pixel_scale, Image.INTERPOLATE_NEAREST)
	if get_width() == img.get_width() and get_height() == img.get_height():
		update(img)
	else:
		set_image(img)
