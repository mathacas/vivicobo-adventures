@tool
class_name UIGroupPanel
extends PanelContainer
## A group of controls, in one of two looks ("Anatomia de painel" in docs/design-system.md):
##   FRAME (a SECTION inside a window): a 1 px line around the controls, no background of its
##         own, the title (the LEGEND, in capitals) "eating" a piece of the top line. Optional
##         switch in the legend, before the title (`set_legend_switch`): the section's own "on".
##   TAB   (a group ON ITS OWN, outside windows): a small tab with the title on top and a dark
##         background that hugs the controls.
## AUTO (default) = FRAME inside a window (a UIFloatPanel), TAB elsewhere. Put ONE container
## (HBoxContainer / VBoxContainer) inside and the controls inside that. Side by side sections go
## in a UISectionRow (one frame, vertical dividers), never two boxes glued together.
## Clicking the tab / legend folds the group when `collapsible` is on.

## NONE: no line, no legend, only the padding (a window or tab holding ONE group: at most one
##       level of frame, and a lone group needs no name). Its legend switch is hidden.
enum Look { AUTO, TAB, FRAME, NONE }
enum Align { LEFT, CENTER, RIGHT }

@export var title := "Group":
	set(value):
		title = value
		_update_size()
@export var look := Look.AUTO:
	set(value):
		look = value
		_update_size()
## FRAME: where the legend sits on the top line. One alignment per window.
@export var title_align := Align.LEFT:
	set(value):
		title_align = value
		_update_size()
## TAB look: space between the inside of the border and the controls (base px). The FRAME look
## uses ONE value for every section, from the theme (UISection > padding, frame_padding()).
@export_range(0, 16) var padding := UIPalette.PAD_S:
	set(value):
		padding = value
		_update_size()
## Tint over the sprites (white = as drawn). TAB look: "tab" + "panel" pieces of the UI skin sheet.
@export var tint := Color.WHITE:
	set(value):
		tint = value
		queue_redraw()
## Clicking the tab / legend folds / opens the group (folded = only the tab / legend shows).
@export var collapsible := false:
	set(value):
		collapsible = value
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW
		queue_redraw()
## Folded: only the tab / legend (with collapsible on, a click on it opens the group again).
@export var collapsed := false:
	set(value):
		var changed := value != collapsed
		collapsed = value
		_apply_collapsed()
		if changed and not Engine.is_editor_hint():
			collapsed_changed.emit(collapsed)

signal collapsed_changed(collapsed: bool)

## Theme type of the FRAME look (colors line_color / font_color; constants legend_inset, legend_gap).
const SECTION_TYPE := &"UISection"
## Defaults when the theme has none.
const LEGEND_INSET := UIPalette.PAD_L
const LEGEND_GAP := 2

## Set by a UISectionRow holding it: the row draws the frame; this only draws its legend.
## [is first, is last] in the row.
var in_row := false
var row_edges := [true, true]
## The control in the legend, before the title (the section's switch). null = none.
var legend_switch: Control
var _legend_holder: Control

var _style := StyleBoxEmpty.new()
var _update_pending := false
var _in_window := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override(&"panel", _style)


## The panel style is made in code (tab height + padding): never save it in a scene (a saved
## copy would replace it on load).
func _validate_property(property: Dictionary) -> void:
	if property.name == "theme_override_styles/panel":
		property.usage = PROPERTY_USAGE_NONE


func _ready() -> void:
	_update_size()
	UISkin.watch(self)


func _notification(what: int) -> void:
	# Deferred and once per frame: updating the size can itself send THEME_CHANGED again.
	if what == NOTIFICATION_THEME_CHANGED and not _update_pending:
		_update_pending = true
		_update_size.call_deferred()
	elif what == NOTIFICATION_ENTER_TREE:
		var n := get_parent()
		_in_window = false
		while n:
			if n is UIFloatPanel:
				_in_window = true
				break
			n = n.get_parent()
		_update_size()
	elif what == NOTIFICATION_SORT_CHILDREN:
		_place_legend_switch()
	elif what == NOTIFICATION_MOUSE_EXIT and _hover_tab:
		_hover_tab = false
		queue_redraw()


## The look in use (AUTO resolved: FRAME inside a window, TAB elsewhere).
func resolved_look() -> Look:
	if look != Look.AUTO:
		return look
	return Look.FRAME if _in_window or in_row else Look.TAB


## FRAME: puts `c` in the legend, before the title (the section's "on"). Its text is not shown.
func set_legend_switch(c: Control) -> void:
	legend_switch = c
	if c.get_parent():
		c.get_parent().remove_child(c)
	# In a 0-size holder: the panel never counts the switch in its own minimum size (folded = the
	# legend's height only); placed by hand in _place_legend_switch.
	if _legend_holder == null:
		_legend_holder = Control.new()
		_legend_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_legend_holder, false, Node.INTERNAL_MODE_FRONT)
	_legend_holder.add_child(c)
	c.minimum_size_changed.connect(_update_size)
	_update_size()


func _update_size() -> void:
	_update_pending = false
	if get_theme_stylebox(&"panel") != _style:
		add_theme_stylebox_override(&"panel", _style)  # A scene saved an old copy: use ours.
	var margins := _frame_margins() if resolved_look() == Look.FRAME else (_none_margins() if resolved_look() == Look.NONE else _tab_margins())
	# Only touch the style when it really changes: every change re-sends THEME_CHANGED.
	if Vector4(_style.content_margin_left, _style.content_margin_top, _style.content_margin_right,
			_style.content_margin_bottom) != margins:
		_style.content_margin_left = margins.x
		_style.content_margin_top = margins.y
		_style.content_margin_right = margins.z
		_style.content_margin_bottom = margins.w
		update_minimum_size()
	if is_inside_tree():
		# Never narrower than its tab / legend.
		var w := 0.0 if resolved_look() == Look.NONE else UIGroupTab.tab_size(self, title).x if resolved_look() == Look.TAB \
				else legend_size().x + 2 * _legend_inset()
		if custom_minimum_size.x != w:
			custom_minimum_size.x = w
	if legend_switch and resolved_look() in [Look.TAB, Look.NONE]:
		legend_switch.visible = false  # Only the FRAME look has a legend (NONE: the window has the master).
	queue_sort()
	queue_redraw()


## [left, top, right, bottom] of the TAB look: the drawn border (1 art px) + padding.
func _tab_margins() -> Vector4:
	if collapsed:  # Only the tab: no panel under it.
		return Vector4(0, UIGroupTab.TAB_HEIGHT, 0, 0)
	var side := UISkin.SCALE + padding
	return Vector4(side, UIGroupTab.TAB_HEIGHT + UISkin.SCALE + padding, side, side)


## [left, top, right, bottom] of the FRAME look: the legend's height on top, the 1 px line +
## padding on the sides (inside a UISectionRow the row's line counts only on its outer edges).
func _frame_margins() -> Vector4:
	var h := legend_size().y
	if collapsed:
		return Vector4(0, h, 0, 0)
	var line := 0 if frameless() else 1
	var pad := frame_padding(self)
	var left := (line if not in_row or row_edges[0] else 0) + pad
	var right := (line if not in_row or row_edges[1] else 0) + pad
	return Vector4(left, h + pad, right, line + pad)


## [left, top, right, bottom] of the NONE look: the section padding, no line, no legend.
func _none_margins() -> Vector4:
	var pad := frame_padding(self)
	return Vector4(pad, pad, pad, pad)


## A skin's FRAMELESS section (theme UISection > frameless = 1; rule 79): no line at all, the
## legend is a small muted heading over the rows and its switch sits at the right end, lined up
## with the rows' controls. The pixel theme has no such constant: the 1 px frame as always.
func frameless() -> bool:
	return UISkin.flat != null and has_theme_constant(&"frameless", SECTION_TYPE) \
			and get_theme_constant(&"frameless", SECTION_TYPE) == 1


## The FRAME look's room from the line to the controls: one value for every section, from the
## theme (UISection > padding; the Theme Lab edits it), PAD_L without one.
static func frame_padding(c: Control) -> int:
	return c.get_theme_constant(&"padding", SECTION_TYPE) if c.has_theme_constant(&"padding", SECTION_TYPE) \
			else UIPalette.PAD_L


# --- FRAME: the legend ---

func _font() -> Font:
	return get_theme_font(&"font", &"UITabLabel")


func _font_size() -> int:
	return get_theme_font_size(&"font_size", &"UITabLabel")


func _caps() -> int:
	return UIFonts.spec(UIPalette.SMALL_FONT)[3]


func _legend_gap() -> int:
	return get_theme_constant(&"legend_gap", SECTION_TYPE) if has_theme_constant(&"legend_gap", SECTION_TYPE) else LEGEND_GAP


func _legend_inset() -> int:
	return get_theme_constant(&"legend_inset", SECTION_TYPE) if has_theme_constant(&"legend_inset", SECTION_TYPE) else LEGEND_INSET


## The legend: gap + [switch + space] + TITLE + gap; as tall as the capitals (or the switch).
func legend_size() -> Vector2:
	var text_w := ceilf(_font().get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x)
	var w := _legend_gap() * 2 + text_w
	var h := float(_caps())
	if legend_switch and legend_switch.visible:
		var s := legend_switch.get_combined_minimum_size()
		w += s.x + UIPalette.SPACE_M
		h = maxf(h, s.y)
	return Vector2(w, h)


## Where the legend sits (this group's own pixels): on the top line, aligned by title_align.
func legend_rect() -> Rect2:
	var s := legend_size()
	var inset := _legend_inset()
	var x := float(inset)
	match title_align:
		Align.CENTER:
			x = floorf((size.x - s.x) / 2.0)
		Align.RIGHT:
			x = size.x - inset - s.x
	return Rect2(x, 0, s.x, s.y)


## The y of the top line: the middle of the legend (whole px).
func line_y() -> int:
	return int(legend_size().y) / 2


func _section_color(name: StringName, fallback: Color) -> Color:
	return get_theme_color(name, SECTION_TYPE) if has_theme_color(name, SECTION_TYPE) else fallback


func _place_legend_switch() -> void:
	if legend_switch == null or not legend_switch.visible:
		return
	var r := legend_rect()
	var s := legend_switch.get_combined_minimum_size()
	fit_child_in_rect(_legend_holder, Rect2())
	var x := r.position.x + _legend_gap()
	if frameless():  # At the right end, over the rows' controls.
		x = size.x - frame_padding(self) - s.x
	legend_switch.position = Vector2(x, floorf((r.size.y - s.y) / 2.0))
	legend_switch.size = s


func _draw() -> void:
	if resolved_look() == Look.NONE:
		return  # Only the padding: nothing drawn.
	if resolved_look() == Look.FRAME:
		_draw_frame()
		return
	var tab_h := UIGroupTab.TAB_HEIGHT
	var hot := collapsible and _hover_tab
	if collapsed:
		UIGroupTab.draw_tab(self, Vector2.ZERO, title, tint, 0.0, UIPalette.HOVER if hot else Color(0, 0, 0, 0))
		return
	# Panel first, then the tab ON TOP going down by the panel's top border: the tab covers that
	# border (and the panel's cut corner) under it, and its sides continue into the panel's
	# sides = ONE shape, with whatever art the skin has (no extra piece needed).
	UISkin.draw_nine(self, "panel", Rect2(0, tab_h, size.x, size.y - tab_h), tint)
	var border := UISkin.margins("panel").y * UISkin.SCALE
	UIGroupTab.draw_tab(self, Vector2.ZERO, title, tint, border, UIPalette.HOVER if hot else Color(0, 0, 0, 0))


## The outline of `rect` with round corners (`radius`), open on the top side between x `gap_from`
## and `gap_to`: from the gap's right end, clockwise, back to its left end.
static func _open_round_frame(rect: Rect2, radius: float, gap_from: float, gap_to: float) -> PackedVector2Array:
	var rad := minf(radius, minf(rect.size.x, rect.size.y) / 2.0)
	var pts := PackedVector2Array([Vector2(clampf(gap_to, rect.position.x + rad, rect.end.x - rad), rect.position.y)])
	var corners := [[rect.end.x - rad, rect.position.y + rad, -PI / 2.0], [rect.end.x - rad, rect.end.y - rad, 0.0],
			[rect.position.x + rad, rect.end.y - rad, PI / 2.0], [rect.position.x + rad, rect.position.y + rad, PI]]
	for c: Array in corners:
		for i in 7:
			var a: float = c[2] + PI / 2.0 * i / 6.0
			pts.append(Vector2(c[0], c[1]) + Vector2(cos(a), sin(a)) * rad)
	pts.append(Vector2(clampf(gap_from, rect.position.x + rad, rect.end.x - rad), rect.position.y))
	return pts


## The 1 px frame (square corners; a skin's chip radius) with the top line broken under the legend,
## and the legend.
func _draw_frame() -> void:
	var line := _section_color(&"line_color", UIPalette.BORDER)
	var r := legend_rect()
	var y := line_y()
	var bare := frameless()
	if bare:
		pass  # No line: the heading and the space say where a section starts.
	elif UISkin.flat and not in_row and not collapsed:
		# A skin (rule 79): the same frame with the skin's chip corners, smooth, still open under
		# the legend.
		var chip := float(UISkin.flat.call(&"tok", &"radius_chip", 6))
		draw_polyline(_open_round_frame(Rect2(0.5, y + 0.5, size.x - 1.0, size.y - y - 1.0), chip,
				r.position.x, r.end.x), line, 1.0, true)
	elif not in_row:
		var w := int(size.x)
		var b := int(size.y) - 1
		# Top line, left and right of the legend.
		draw_rect(Rect2(0, y, r.position.x, 1), line)
		draw_rect(Rect2(r.end.x, y, w - r.end.x, 1), line)
		if not collapsed:
			draw_rect(Rect2(0, y, 1, b - y + 1), line)
			draw_rect(Rect2(w - 1, y, 1, b - y + 1), line)
			draw_rect(Rect2(0, b, w, 1), line)
	var hot := collapsible and _hover_tab
	var color := UIPalette.HOVER if hot else _section_color(&"font_color", UIPalette.TEXT)
	var x := r.position.x + _legend_gap()
	if legend_switch and legend_switch.visible and not bare:
		x += legend_switch.get_combined_minimum_size().x + UIPalette.SPACE_M
	var caps := _caps()
	var baseline := Vector2(x, floorf((r.size.y - caps) / 2.0) + caps)
	draw_string(_font(), baseline.round(), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(), color)


# --- Fold / open (collapsible) ---

var _hover_tab := false


func _apply_collapsed() -> void:
	for c in get_children():
		if c is CanvasItem:
			(c as CanvasItem).visible = not collapsed
	_update_size()


func _tab_rect() -> Rect2:
	if resolved_look() == Look.FRAME:
		return legend_rect()
	return Rect2(Vector2.ZERO, UIGroupTab.tab_size(self, title))


func _gui_input(event: InputEvent) -> void:
	if not collapsible:
		return
	var mm := event as InputEventMouseMotion
	if mm:
		var over := _tab_rect().has_point(mm.position)
		if over != _hover_tab:
			_hover_tab = over
			queue_redraw()
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _tab_rect().has_point(mb.position):
		collapsed = not collapsed
		accept_event()
