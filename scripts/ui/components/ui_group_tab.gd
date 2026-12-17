@tool
class_name UIGroupTab
extends Control
## Small "folder tab" with a title (tab font, in CAPITALS), the top of a UIGroupPanel. On its own it is
## a section title for lists and menus. Look: the "tab" piece of the UI skin sheet (UISkin).

## Tab height on screen (UIPalette.TAB_HEIGHT).
const TAB_HEIGHT := UIPalette.TAB_HEIGHT
## Where the capitals start inside the tab: border + light line (2 art px) + 1 px of air.
const TEXT_TOP := UISkin.SCALE * 2 + UIPalette.PAD_XS
## Room on EACH side of the text (the same on both: the font's 1 px after the last letter is
## not counted as room).
const TEXT_SIDE := UIPalette.PAD_M

@export var text := "Group":
	set(value):
		text = value
		update_minimum_size()
		queue_redraw()
## Tint over the sprite (white = as drawn).
@export var tint := Color.WHITE:
	set(value):
		tint = value
		queue_redraw()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	UISkin.watch(self)


func _get_minimum_size() -> Vector2:
	return tab_size(self, text)


func _draw() -> void:
	draw_tab(self, Vector2.ZERO, text, tint)


## Size of a tab with `title` (small font + padding), width rounded to whole art pixels.
static func tab_size(item: Control, title: String) -> Vector2:
	var font := item.get_theme_font(&"font", &"UITabLabel")
	var font_size := item.get_theme_font_size(&"font_size", &"UITabLabel")
	var w := ceilf(font.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	w += TEXT_SIDE * 2 - 1  # -1: the advance of the last letter leaves 1 px of its own.
	return Vector2(ceilf(w / UISkin.SCALE) * UISkin.SCALE, TAB_HEIGHT)


## `overlap`: extra px the tab body goes DOWN (over the top border of the panel under it).
## `text_color`: alpha 0 = the theme's (UITabLabel); e.g. HOVER on a clickable tab.
static func draw_tab(item: Control, pos: Vector2, title: String, tint := Color.WHITE,
		overlap := 0.0, text_color := Color(0, 0, 0, 0)) -> void:
	var s := tab_size(item, title)
	UISkin.draw_nine(item, "tab", Rect2(pos, s + Vector2(0, overlap)), tint)
	var font := item.get_theme_font(&"font", &"UITabLabel")
	var font_size := item.get_theme_font_size(&"font_size", &"UITabLabel")
	var font_color := text_color if text_color.a > 0.0 else item.get_theme_color(&"font_color", &"UITabLabel")
	# Capitals sit ON the baseline: baseline = top of the capitals + their height.
	var caps: int = UIFonts.spec(UIPalette.SMALL_FONT)[3]
	var baseline := pos + Vector2(TEXT_SIDE, TEXT_TOP + caps)
	item.draw_string(font, baseline.round(), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, font_color)
