@tool
class_name UITextButton
extends Button
## Text button of the design system. Pick its weight with `variant`:
##   PRIMARY   light (white): the main action of a group (Confirm, Play...)
##   SECONDARY dark: everything else. With `toggle_mode` on it becomes the MARKED toggle
##             (UIButtonToggle): marked = the sunken piece painted yellow with INK text (tags, the
##             debug bars, a choice row; use a ButtonGroup for "pick one" rows). A plain button
##             pressed for an instant keeps the dark look (yellow text, no yellow box).
##   GHOST     just text: low-key actions (Back, Cancel, links)
## Never takes keyboard focus (Space is "interact" in the game).

enum Variant { PRIMARY, SECONDARY, GHOST }

const TYPES: Array[StringName] = [&"UIButtonPrimary", &"UIButtonSecondary", &"UIButtonGhost"]
## The marked toggle (a secondary with toggle_mode): marked = yellow box, INK text.
const TOGGLE_TYPE := &"UIButtonToggle"

@export var variant := Variant.SECONDARY:
	set(value):
		variant = value
		_pick()
## Size of the scale (UISizes.BUTTON). It only picks the theme variation ("UIButtonPrimaryL"):
## the numbers live in the theme. M = the default. Never stretch the height by hand.
@export var ui_size := UISizes.DEFAULT:
	set(value):
		ui_size = UISizes.valid(UISizes.BUTTON, value)
		_pick()


## An icon of the UI sheet beside the text (UIIcon.Icon); -1 = none. It never makes the button
## taller: size M draws the 7x7 icon, bigger sizes the 10x10.
@export var icon_index := -1:
	set(value):
		icon_index = value
		_place_icon()
## RIGHT = text on the LEFT, icon at the right end (a row that opens something). LEFT = icon,
## then the text.
enum IconSide { LEFT, RIGHT }
@export var icon_side := IconSide.RIGHT:
	set(value):
		icon_side = value
		_place_icon()
## Another icon art instead of the sheet (the game coin): white art, tinted with the text color
## like the sheet icons; it takes the place of `icon_index`. Size M uses `icon_texture`, bigger sizes `icon_texture_large` when set.
@export var icon_texture: Texture2D:
	set(value):
		icon_texture = value
		_place_icon()
@export var icon_texture_large: Texture2D:
	set(value):
		icon_texture_large = value
		_place_icon()

## Transparent stand-ins (one per width): they keep the icon's room in the button's layout.
static var _spacers := {}


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	theme_type_variation = &"UIButtonSecondary"


func _validate_property(property: Dictionary) -> void:
	if property.name == "ui_size":  # The sizes that exist today, as a menu.
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = UISizes.hint(UISizes.BUTTON)


func _icon_side_px() -> int:
	var art := _art()
	if art:
		return int(art.get_width())
	return UIIcon.side(ui_size == UISizes.DEFAULT)


## The colored art for this size (null = use the sheet icon).
func _art() -> Texture2D:
	if ui_size != UISizes.DEFAULT and icon_texture_large:
		return icon_texture_large
	return icon_texture


func has_icon() -> bool:
	return icon_index >= 0 or icon_texture != null


## The Button lays out a transparent stand-in as wide as the icon (so its height never grows);
## the icon itself is drawn in _draw, centered on the text band.
func _place_icon() -> void:
	if not has_icon():
		icon = null
		queue_redraw()
		return
	var w := _icon_side_px()
	if not _spacers.has(w):
		_spacers[w] = ImageTexture.create_from_image(Image.create_empty(w, 1, false, Image.FORMAT_RGBA8))
	icon = _spacers[w]
	icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT if icon_side == IconSide.RIGHT else HORIZONTAL_ALIGNMENT_LEFT
	if icon_side == IconSide.RIGHT:
		alignment = HORIZONTAL_ALIGNMENT_LEFT
	queue_redraw()


func _draw() -> void:
	if not has_icon():
		return
	var mode := get_draw_mode()
	var box_name: StringName = [&"normal", &"pressed", &"hover", &"disabled", &"hover_pressed"][mode]
	var color_name: StringName = [&"font_color", &"font_pressed_color", &"font_hover_color",
			&"font_disabled_color", &"font_hover_pressed_color"][mode]
	var box := get_theme_stylebox(box_name)
	var side := _icon_side_px()
	var band := size.y - box.content_margin_top - box.content_margin_bottom
	var y := box.content_margin_top + floorf((band - side) / 2.0)
	var x := size.x - box.content_margin_right - side if icon_side == IconSide.RIGHT else box.content_margin_left
	var art := _art()
	if art:
		var h := int(art.get_height())
		draw_texture(art, Vector2(x, box.content_margin_top + floorf((band - h) / 2.0)), get_theme_color(color_name))
		return
	UIIcon.draw_icon(self, icon_index, Rect2(x, y, side, side), side == UIIcon.SMALL_SIZE, get_theme_color(color_name))


func _pick() -> void:
	theme_type_variation = UISizes.variation(TYPES[variant], ui_size)
	_pick_toggle()
	if has_icon():
		_place_icon()


## toggle_mode is set after the constructor (code) or before ready (scene): checked again at ready.
func _notification(what: int) -> void:
	if what == NOTIFICATION_READY:
		_pick_toggle()


## A secondary M button with toggle_mode = the marked toggle (UIButtonToggle). A variation set by
## hand (tabs, lists...) is kept.
func _pick_toggle() -> void:
	if toggle_mode and variant == Variant.SECONDARY and ui_size == UISizes.DEFAULT \
			and theme_type_variation == TYPES[Variant.SECONDARY]:
		theme_type_variation = TOGGLE_TYPE


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)
