@tool
class_name UIDropdown
extends OptionButton
## Pick one from a list (dark button + arrow, opens a dark list). Fill it with `options` in the
## Inspector (or add_item from code); read `selected` / listen to `item_selected`.

@export var options := PackedStringArray():
	set(value):
		options = value
		_fill()


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	theme_type_variation = &"UIButtonSecondary"


func _fill() -> void:
	var keep := selected
	clear()
	for option in options:
		add_item(option)
	if item_count > 0:
		select(clampi(keep, 0, item_count - 1))


## Side of a color swatch (base px): the small icon size, so the row keeps its height.
const SWATCH := 7


## Adds an item with a swatch of `color` before its name (a list of color tokens: the real color
## each name stands for). The closed button shows the chosen item's swatch too.
func add_swatch_item(label: String, color: Color, id := -1) -> void:
	add_icon_item(swatch(color), label, id)


## A SWATCH x SWATCH square of `color` (opaque) in a 1 px BORDER rim (dark colors stay visible on
## the dark list). Whole pixels, no filtering.
static func swatch(color: Color) -> ImageTexture:
	var img := Image.create(SWATCH, SWATCH, false, Image.FORMAT_RGBA8)
	img.fill(UIPalette.BORDER)
	img.fill_rect(Rect2i(1, 1, SWATCH - 2, SWATCH - 2), Color(color, 1.0))
	return ImageTexture.create_from_image(img)


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
