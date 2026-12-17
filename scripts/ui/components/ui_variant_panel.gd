@tool
class_name UIVariantPanel
extends PanelContainer
## A Header / Banner / Panel / Tag in the colors of a UIVariant (made in the UI Workshop).
## `text` shows a title in the variant's text color and case; for a Panel leave it empty and add
## your own children (one container) inside.

@export var variant: UIVariant:
	set(value):
		if variant and variant.changed.is_connected(_apply):
			variant.changed.disconnect(_apply)
		variant = value
		if variant:
			variant.changed.connect(_apply)
		_apply()
@export var text := "":
	set(value):
		text = value
		_apply()

var _style := UIVariantStyleBox.new()
var _label: Label


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_PASS
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label, false, Node.INTERNAL_MODE_FRONT)
	add_theme_stylebox_override(&"panel", _style)


func _ready() -> void:
	_apply()


func _apply() -> void:
	if _label == null:
		return
	_style.variant = variant
	_label.visible = not text.is_empty()
	if variant == null:
		_label.text = text
		return
	_label.text = variant.cased(text)
	_label.theme_type_variation = &"UITitle" if variant.bold else &""
	_label.add_theme_color_override(&"font_color", variant.text)
	update_minimum_size()
	queue_redraw()


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
