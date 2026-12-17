@tool
class_name UIWindowHeader
extends HBoxContainer
## The HEADER of a window ("Anatomia de painel" in docs/design-system.md): ONE line, always in
## this order:   [icon] TITLE  [master]  ...........  [actions] [X]
##   icon:    optional, before the title (`icon_index`; color = theme icon_color).
##   title:   the window's name, in capitals, in the title style (UITitle). One per window.
##   master:  the window's "on" switch (optional; a panel hands it over with set_master()).
##   actions: in debug and tools, the save corner (Default / Revert / Save: a UISaveBar or the
##            UIPresetBar of a panel, add_action()). In the game the Header has no Save: confirming
##            goes at the bottom.
##   X:       closes the window (`close_pressed`).
## The UIFloatPanel builds one on top of its content; a game screen can use it too. Empty parts
## take no room. The empty parts of the row let clicks through (the window drags by them).
## NAMED VARIANTS (`variant`, VARIANTS): each one = a theme type UIWindowHeader<Name> with
##   tint_color (the strip; transparent = no strip), font_color (the title), icon (UIIcon.Icon
##   index, -1 = none) and icon_color. "" = the theme's default (UIWindowHeader > default_variant,
##   an index in VARIANTS; "plain" = no color, title only). "debug" = purple strip + bug icon.
##   Edited in the Theme Lab (piece "Header"). "custom" = this node's own tinted / tint_color /
##   icon_index (set by code; setting any of them switches to "custom").
## The STRIP is a colored band BEHIND the row (never over the title, icon or buttons): a
## UIFloatPanel paints it from its own top edge (theme tint_height), a loose header its own rect.
## Theme type UIWindowHeader: tint_height, icon_gap, icon_offset_y, default_variant (+ fallbacks).

signal close_pressed
## The strip or the icon changed (the window repaints and re-measures).
signal look_changed

## Room before the title: the same as the X's own room inside its button (PAD_M), so the title's
## ink and the X's ink sit at the same distance from the window's sides.
const TITLE_INSET := UIPalette.PAD_M
## Name of the debug icon in UIIcon.Icon (looked up by name: no icon yet = no icon, no error).
const DEBUG_ICON := "BUG"
const THEME_TYPE := &"UIWindowHeader"
## Fallbacks when the theme has none.
const ICON_GAP := UIPalette.SPACE_XL
const ICON_OFFSET_Y := -1

## The named looks, in order (default_variant is an index here). New one = a name here + its
## theme type in build_theme.gd.
const VARIANTS: Array[StringName] = [&"plain", &"debug", &"red", &"yellow", &"purple", &"green", &"blue"]
const CUSTOM := &"custom"

## Which named look ("" = the theme's default; see VARIANTS). "custom" = the props below.
@export var variant := &"":
	set(value):
		variant = value
		_apply_variant()
## Debug / tool window = the "debug" variant (purple strip + bug). Off = the default look.
@export var debug := false:
	set(value):
		debug = value
		variant = &"debug" if value else &""
## The colored strip behind the row (from the variant; setting it = "custom").
@export var tinted := false:
	set(value):
		tinted = value
		_custom()
		queue_redraw()
		look_changed.emit()
## The strip's color; transparent = the theme's (UIWindowHeader > tint_color).
@export var tint_color := Color(0, 0, 0, 0):
	set(value):
		tint_color = value
		_custom()
		queue_redraw()
		look_changed.emit()
## Icon before the title (UIIcon.Icon, small row); -1 = none.
@export var icon_index := -1:
	set(value):
		icon_index = value
		_custom()
		_sync_icon()
		look_changed.emit()
## The variant's title color (transparent = the title style's own).
var title_color := Color(0, 0, 0, 0)
## The variant's icon color (transparent = UIWindowHeader > icon_color).
var variant_icon_color := Color(0, 0, 0, 0)
var _from_variant := false  # The setters above run from _apply_variant: not "custom".

## Shown in CAPITALS.
@export var title := "Window":
	set(value):
		title = value
		if _title:
			_title.text = _caption(value)
@export var show_close := true:
	set(value):
		show_close = value
		if close_button:
			close_button.visible = value

var close_button: UIIconToggle
## Where the switch and the actions go (add with set_master / add_action).
var master_slot: HBoxContainer
var actions: HBoxContainer
## The title text and the icon before it (hidden while there is none).
var title_label: Label
var icon: UIIcon
var _title: Label
var _lead_row: HBoxContainer
## Holds the icon at its size; the icon sits icon_offset_y inside it (optical center).
var _icon_holder: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", UIPalette.SPACE_L)
	# Lead = [inset] [icon] TITLE.
	var lead := MarginContainer.new()
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.add_theme_constant_override(&"margin_left", TITLE_INSET)
	for side: String in ["right", "top", "bottom"]:
		lead.add_theme_constant_override("margin_" + side, 0)
	lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(lead, false, Node.INTERNAL_MODE_FRONT)
	_lead_row = HBoxContainer.new()
	_lead_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.add_child(_lead_row)
	_icon_holder = Control.new()
	_icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon_holder.visible = false
	_lead_row.add_child(_icon_holder)
	icon = UIIcon.new()
	icon.small = true
	_icon_holder.add_child(icon)
	_title = Label.new()
	title_label = _title
	_title.theme_type_variation = &"UITitle"
	_title.text = title.to_upper()
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lead_row.add_child(_title)
	master_slot = _box()
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size.x = UIPalette.SPACE_XXL
	add_child(spacer, false, Node.INTERNAL_MODE_FRONT)
	actions = _box()
	close_button = UIIconToggle.new()
	close_button.icons = [UIIcon.Icon.CLOSE]
	close_button.state_names = ["Close"]
	close_button.tooltip_text = "Close"
	close_button.variant = UITextButton.Variant.GHOST
	close_button.small = true
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(close_button, false, Node.INTERNAL_MODE_FRONT)
	close_button.pressed.connect(func() -> void: close_pressed.emit())
	_sync()
	_sync_icon()


## The debug icon's index in the sheet, or -1 while the sheet / enum has none yet.
static func debug_icon_index() -> int:
	var i: int = UIIcon.Icon.get(DEBUG_ICON, -1)
	if i < 0:
		return -1
	var sheet := load(UIIcon.SHEET) as Texture2D
	return i if sheet and sheet.get_width() >= (i + 1) * UIIcon.CELL else -1


# --- Named variants (theme UIWindowHeader<Name>) ---

## The theme type of a variant name ("red" -> UIWindowHeaderRed).
static func variant_type(name: StringName) -> StringName:
	return StringName("UIWindowHeader" + String(name).capitalize().replace(" ", ""))


## The variant shown now: `variant`, or the theme's default when "".
func resolved_variant() -> StringName:
	if not variant.is_empty():
		return variant
	var i := _theme_int(&"default_variant", 0)
	return VARIANTS[clampi(i, 0, VARIANTS.size() - 1)]


## A setter run by code (not by the variant) = this header has its own look now.
func _custom() -> void:
	if not _from_variant and variant != CUSTOM:
		variant = CUSTOM


## Reads the variant's theme type into the look (strip, title, icon). Needs the theme (in tree).
func _apply_variant() -> void:
	if not is_inside_tree() or resolved_variant() == CUSTOM:
		return
	var t := variant_type(resolved_variant())
	var strip := get_theme_color(&"tint_color", t) if has_theme_color(&"tint_color", t) else Color(0, 0, 0, 0)
	_from_variant = true
	tinted = strip.a > 0.0
	tint_color = strip
	icon_index = get_theme_constant(&"icon", t) if has_theme_constant(&"icon", t) else -1
	_from_variant = false
	title_color = get_theme_color(&"font_color", t) if has_theme_color(&"font_color", t) else Color(0, 0, 0, 0)
	variant_icon_color = get_theme_color(&"icon_color", t) if has_theme_color(&"icon_color", t) else Color(0, 0, 0, 0)
	# The title and the X in the variant's text color (a light strip takes dark text).
	if title_color.a > 0.0:
		_title.add_theme_color_override(&"font_color", title_color)
	else:
		_title.remove_theme_color_override(&"font_color")
	close_button.ink = title_color  # Transparent = the plain GHOST look.
	if UISkin.flat and not tinted:
		# A skin on a plain header: the X is a quiet, full-size glyph (the title carries the color).
		close_button.ink = UIPalette.TEXT_MUTED
		close_button.small = false
	_apply_look()


# --- Look (theme UIWindowHeader) ---

## The strip's color: this header's own, else the theme's, else the debug purple.
func strip_color() -> Color:
	if tint_color.a > 0.0:
		return tint_color
	return get_theme_color(&"tint_color", THEME_TYPE) if has_theme_color(&"tint_color", THEME_TYPE) else UIPalette.DEBUG_TINT


func icon_color() -> Color:
	if variant_icon_color.a > 0.0:
		return variant_icon_color
	return get_theme_color(&"icon_color", THEME_TYPE) if has_theme_color(&"icon_color", THEME_TYPE) else UIPalette.DEBUG_ICON


func _theme_int(key: StringName, fallback: int) -> int:
	return get_theme_constant(key, THEME_TYPE) if has_theme_constant(key, THEME_TYPE) else fallback


## Draws the strip in `rect` of `ci` (a window or this header): the color, with its light line on
## top (1 ramp step up, like the skin's own light line).
func draw_strip(ci: CanvasItem, rect: Rect2) -> void:
	var c := strip_color()
	ci.draw_rect(rect, c)
	ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1)), UIPalette.ramp_step(c, UIPalette.STEP_HIGHLIGHT))


## Loose header (not in a UIFloatPanel): paints its own rect. Drawn before the children = behind.
func _draw() -> void:
	if tinted and not get_parent() is UIFloatPanel:
		draw_strip(self, Rect2(Vector2.ZERO, size))


## Icon shown only when one is set and drawn on the sheet (never a placeholder).
func _sync_icon() -> void:
	if icon == null:
		return
	var sheet := load(UIIcon.SHEET) as Texture2D
	var ok := icon_index >= 0 and sheet and sheet.get_width() >= (icon_index + 1) * UIIcon.CELL
	_icon_holder.visible = ok
	if ok:
		icon.index = icon_index
	_apply_look()


## Theme values: icon color, gap to the title, the icon's optical offset.
func _apply_look() -> void:
	if icon == null or not is_inside_tree():
		return
	icon.color = icon_color()
	_lead_row.add_theme_constant_override(&"separation", _theme_int(&"icon_gap", ICON_GAP))
	if UISkin.flat and icon.skin_side == 0.0:
		icon.skin_side = 10.0  # A skin's vector icon: big enough to read next to the title (7 looked pixel).
	var s := icon.custom_minimum_size
	_icon_holder.custom_minimum_size = s
	icon.position = Vector2(0, _theme_int(&"icon_offset_y", ICON_OFFSET_Y))
	icon.size = s
	# A skin's title drop shadow (theme UIWindowHeader > title_shadow_y; the pixel theme has none):
	# only on a colored strip, never over the plain surface.
	if _title and has_theme_constant(&"title_shadow_y", THEME_TYPE):
		if tinted:
			_title.add_theme_constant_override(&"shadow_offset_y", get_theme_constant(&"title_shadow_y", THEME_TYPE))
		else:
			_title.remove_theme_constant_override(&"shadow_offset_y")


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_title.text = _caption(title)
		_apply_variant()
		_apply_look()
		queue_redraw()


## The title as shown: in CAPITALS, unless the theme says otherwise (UIWindowHeader > title_caps
## = 0: a skin's title style written as is, e.g. "HUD Layout").
func _caption(t: String) -> String:
	if is_inside_tree() and has_theme_constant(&"title_caps", THEME_TYPE) and get_theme_constant(&"title_caps", THEME_TYPE) == 0:
		return t
	return t.to_upper()


## Puts `c` in the master slot (the window's "on"), after the title.
func set_master(c: Control) -> void:
	_adopt(c, master_slot)


## Adds `c` to the actions (right side, before the X): the save corner of a panel.
func add_action(c: Control) -> void:
	_adopt(c, actions)


func _adopt(c: Control, box: HBoxContainer) -> void:
	if c.get_parent():
		c.reparent(box, false)
	else:
		box.add_child(c)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not c.visibility_changed.is_connected(_sync):
		c.visibility_changed.connect(_sync)
	_sync()


## Hides the empty slots (no room taken).
func _sync() -> void:
	for box: HBoxContainer in [master_slot, actions]:
		box.visible = box.get_children().any(func(c: Node) -> bool: return (c as Control).visible)


func _box() -> HBoxContainer:
	var b := HBoxContainer.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(b, false, Node.INTERNAL_MODE_FRONT)
	return b
