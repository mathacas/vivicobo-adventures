@tool
class_name UIVariantButton
extends Button
## A button in the colors of a UIVariant (kind Button): normal / hover / pressed / disabled are
## drawn by UIVariantStyleBox, the text uses the variant's text color and case.

@export var variant: UIVariant:
	set(value):
		if variant and variant.changed.is_connected(_apply):
			variant.changed.disconnect(_apply)
		variant = value
		if variant:
			variant.changed.connect(_apply)
		_apply()


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_apply()


func _apply() -> void:
	if variant == null:
		return
	var states := {&"normal": UIVariantStyleBox.State.NORMAL, &"hover": UIVariantStyleBox.State.HOVER,
			&"pressed": UIVariantStyleBox.State.PRESSED, &"hover_pressed": UIVariantStyleBox.State.PRESSED,
			&"disabled": UIVariantStyleBox.State.DISABLED}
	for s: StringName in states:
		var box := UIVariantStyleBox.new()
		box.variant = variant
		box.state = states[s]
		add_theme_stylebox_override(s, box)
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	for c in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		add_theme_color_override(c, variant.text)
	if UISkin.flat:  # A skin (rule 79): no snap to the pixel palette; the box itself fades.
		add_theme_color_override(&"font_disabled_color", Color(variant.text, 0.75))
	else:
		add_theme_color_override(&"font_disabled_color", UIPalette.snap(variant.text.lerp(UIPalette.BORDER, 0.6)))
	if variant.bold:
		add_theme_font_override(&"font", get_theme_font(&"font", &"UITitle"))
	text = variant.cased(text)


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
