@tool
class_name UILabel
extends Label
## A Label that shows the design-system tooltip (small font, wrapped) when you hover it.
## Plain Labels ignore the mouse, so their tooltip_text never shows: use this one for
## parameter names, captions with explanations, etc.

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
