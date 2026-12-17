@tool
class_name UIColorPicker
extends HBoxContainer
## Color picker of the design system: swatches of the Paleta Vivi (one ramp per strip of 8 cells,
## 2 strips per row, so every family lines up), a #rrggbb field
## you can type in, the current color, and optional sliders (Matiz / Saturação / Brilho,
## Opacidade). Two looks:
##   compact = true  (default): just the current-color swatch; click it to open the picker in a
##                   popup next to the swatch, with a title bar to drag it anywhere
##                   (draggable; popup_on_right_edge = the old "glued to the right edge").
##   compact = false: grid + hex field always visible (inline).
## API: `color` (set it from code or the Inspector), signal color_changed(color) when the USER
## picks (or types) a color. Setting `color` from code does not emit.

signal color_changed(color: Color)

@export var color := Color.WHITE:
	set(value):
		color = value
		_refresh()
## Only the swatch; the grid opens in a popup on click.
@export var compact := true:
	set(value):
		compact = value
		_rebuild()
## Swatches per row of the grid. Keep it a multiple of RAMP (8) so each ramp stays on one line.
@export_range(4, 32) var columns := 16:
	set(value):
		columns = value
		_rebuild()
## Size of one swatch in the grid (base px).
@export_range(3, 12, 1) var swatch_size := SWATCH:
	set(value):
		swatch_size = value
		_rebuild()
## Also show sliders for ANY color (Matiz / Saturação / Brilho), not only the palette.
@export var allow_free := false:
	set(value):
		allow_free = value
		_rebuild()
## Show the "Opacidade" (alpha, 0..1) slider. The picked color keeps its alpha.
## To sync with an opacity slider outside: set `color` (or `alpha`) from code — it never emits.
@export var edit_alpha := false:
	set(value):
		edit_alpha = value
		_rebuild()
## Off = grayed in place and does not open (e.g. a Light / Heavy parameter that follows Normal).
@export var editable := true:
	set(value):
		editable = value
		modulate.a = 1.0 if value else 0.4
		if not value and _popup and _popup.visible:
			_popup.hide()
## Compact popup: opens glued to the RIGHT edge of the screen (does not cover the middle).
## Off (default) = opens right next to the swatch (below it, or above if there's no room).
@export var popup_on_right_edge := false
## Compact popup: has a title bar to DRAG the window anywhere on the screen.
@export var draggable := true:
	set(value):
		draggable = value
		_rebuild()

## Alpha only (0..1), same as color.a. Setting it from code does not emit.
var alpha: float:
	get:
		return color.a
	set(value):
		var c := color
		c.a = clampf(value, 0.0, 1.0)
		color = c

static var _palette: PackedColorArray
static var _slots: PackedColorArray
## Colors per ramp of the Paleta Vivi (Palette.RAMP): ramp i = colors i*8 .. i*8+7, dark to light
## (16 ramps = 128 colors). Keep `columns` a multiple of it: 16 = 2 ramps per row.
const RAMP := Palette.RAMP
## Widths (base px): the #rrggbb field and the names of the free sliders (Saturação is the longest).
const HEX_W := 55
const SLIDER_LABEL_W := 28
## Default swatch size in the grid (base px): 1 px frame + 4 px of color + 1 px frame.
const SWATCH := 6

var _swatch: _Swatch
var _popup: PopupPanel
var _content: Control
var _grid: _Grid
var _hex: LineEdit
## Free sliders: hue, saturation, value (and alpha).
var _sliders := {}
var _updating := false
## Hue / saturation / value as the user set them. A gray or black Color forgets its hue (and
## black its saturation), so the sliders keep their own copy and build the color from it.
var _hsv := Vector3(0.0, 0.0, 1.0)
var _from_sliders := false


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_rebuild()


## The grid's cells: the Paleta Vivi in file order (Palette.ALL, generated from the .hex by
## tools/palette/palette_sync.gd; nobody reads the .hex at runtime, rule 72). 16 ramps of RAMP, so
## with `columns` a multiple of RAMP every ramp lines up by itself.
static func palette_slots() -> PackedColorArray:
	if _slots.is_empty():
		_slots = PackedColorArray(Palette.ALL)
	return _slots


## The palette's ramps (families, dark to light): chunks of RAMP colors.
static func ramps() -> Array:
	var out := []
	var s := palette_slots()
	for i in range(0, s.size(), RAMP):
		out.append(Array(s.slice(i, i + RAMP)))
	return out


## The real palette colors only (no empty slots).
static func palette() -> PackedColorArray:
	if _palette.is_empty():
		for c in palette_slots():
			if c.a > 0.0:
				_palette.append(c)
	return _palette


static func is_empty_slot(c: Color) -> bool:
	return c.a == 0.0


func _rebuild() -> void:
	if not is_node_ready():
		return
	for child in get_children(true):
		if child.get_meta(&"ui_color_picker_part", false):
			child.queue_free()
	_swatch = null
	_popup = null
	if compact:
		_swatch = _Swatch.new()
		_swatch.picker = self
		_swatch.custom_minimum_size = Vector2(UIPalette.ROW_HEIGHT, UIPalette.ROW_HEIGHT)
		_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # Stays square in tall rows.
		_swatch.tooltip_text = "Click: pick a color"
		_mark(_swatch)
		add_child(_swatch, false, Node.INTERNAL_MODE_FRONT)
		_popup = PopupPanel.new()
		_popup.add_theme_stylebox_override(&"panel", _popup_style())
		_mark(_popup)
		add_child(_popup, false, Node.INTERNAL_MODE_FRONT)
		_content = _make_content()
		_popup.add_child(_content)
	else:
		_content = _make_content()
		_mark(_content)
		add_child(_content, false, Node.INTERNAL_MODE_FRONT)
	_refresh()


func _popup_style() -> StyleBox:
	var box := get_theme_stylebox(&"panel", &"PopupMenu")
	return box if box else StyleBoxEmpty.new()


func _make_content() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UIPalette.PAD_S)
	if compact and draggable:
		# Title bar: drag it to move the window around the screen.
		var bar := _DragBar.new()
		bar.picker = self
		bar.text = "Color  (drag here)"
		bar.theme_type_variation = &"UIBody"
		bar.tooltip_text = "Drag to move this window"
		column.add_child(bar)
	_grid = _Grid.new()
	_grid.picker = self
	column.add_child(_grid)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	column.add_child(row)
	var current := _Swatch.new()
	current.picker = self
	current.mouse_filter = Control.MOUSE_FILTER_IGNORE
	current.custom_minimum_size = Vector2(UIPalette.ROW_HEIGHT, UIPalette.ROW_HEIGHT)
	row.add_child(current)
	_hex = LineEdit.new()
	_hex.custom_minimum_size.x = HEX_W
	_hex.max_length = 7
	_hex.placeholder_text = "#rrggbb"
	_hex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hex.text_submitted.connect(_on_hex)
	_hex.focus_exited.connect(func() -> void: _on_hex(_hex.text))
	row.add_child(_hex)
	_sliders.clear()
	var specs := []
	if allow_free:
		specs.append(["h", "Matiz", "Tom da cor (vermelho → amarelo → verde → azul → roxo)."])
		specs.append(["s", "Saturação", "0 = cinza, 1 = cor pura."])
		specs.append(["v", "Brilho", "0 = preto, 1 = a cor no máximo de luz."])
	if edit_alpha:
		specs.append(["a", "Opacidade", "0 = invisível, 1 = opaco (alfa)."])
	for spec in specs:
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", UIPalette.SPACE_M)
		var l := Label.new()
		l.text = spec[1]
		l.theme_type_variation = &"UIBody"
		l.custom_minimum_size.x = SLIDER_LABEL_W
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.tooltip_text = spec[2]
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(l)
		var s := UISlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.01
		s.tooltip_text = spec[2]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.value_changed.connect(_on_slider.bind(spec[0]))
		line.add_child(s)
		column.add_child(line)
		_sliders[spec[0]] = s
	return column


func _on_slider(v: float, which: String) -> void:
	if _updating:
		return
	var a := color.a
	match which:
		"h": _hsv.x = v
		"s": _hsv.y = v
		"v": _hsv.z = v
		"a": a = v
	# Hue 1.0 = 0.0 for Color: build it with a tiny bit less so the knob stays at the end.
	var c := Color.from_hsv(minf(_hsv.x, 0.9999), _hsv.y, _hsv.z, a)
	_from_sliders = true
	_pick(c, false)
	_from_sliders = false


func _mark(node: Node) -> void:
	node.set_meta(&"ui_color_picker_part", true)


func _refresh() -> void:
	if _hex and not _hex.has_focus():
		_hex.text = "#" + color.to_html(false)
	# The color came from outside (grid, hex, code): take its h/s/v, but a gray keeps the
	# previous hue and a black keeps hue and saturation (they don't exist in that color).
	if not _from_sliders:
		if color.v > 0.001:
			if color.s > 0.001:
				_hsv.x = color.h
			_hsv.y = color.s
		_hsv.z = color.v
	# Sliders follow without sending it back (no loop).
	_updating = true
	for key in _sliders:
		var s: UISlider = _sliders[key]
		var want: float = {"h": _hsv.x, "s": _hsv.y, "v": _hsv.z, "a": color.a}[key]
		if not is_equal_approx(s.value, want):
			s.value = want
	_updating = false
	for node: Node in [_swatch, _grid, _content]:
		if node:
			_redraw(node)


func _redraw(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).queue_redraw()
	for child in node.get_children():
		_redraw(child)


## The user picked `c` (grid, hex field or sliders). The palette and the hex field keep the
## current alpha; without edit_alpha the color is always opaque.
func _pick(c: Color, close := true) -> void:
	c.a = c.a if edit_alpha else 1.0
	if c.is_equal_approx(color):
		return
	color = c
	color_changed.emit(color)
	if close and _popup and _popup.visible and not allow_free and not edit_alpha:
		_popup.hide()


func _on_hex(text: String) -> void:
	var t := text.strip_edges()
	if not t.begins_with("#"):
		t = "#" + t
	if Color.html_is_valid(t) and t.length() == 7:
		var c := Color.html(t)
		c.a = color.a
		_pick(c, false)
	else:
		_hex.text = "#" + color.to_html(false)  # Invalid: back to the current color.


func _open_popup() -> void:
	if _popup == null or not editable:
		return
	_popup.reset_size()
	var r := _swatch.get_global_rect()
	var psize := Vector2(_popup.get_contents_minimum_size())
	var screen := get_viewport().get_visible_rect().size
	var pos := r.position + Vector2(0, r.size.y + UIPalette.SPACE_M)
	if pos.y + psize.y > screen.y - UIPalette.PAD_L:
		pos.y = r.position.y - psize.y - UIPalette.SPACE_M  # No room below: above the swatch.
	pos.x = clampf(pos.x, UIPalette.PAD_L, maxf(UIPalette.PAD_L, screen.x - psize.x - UIPalette.PAD_L))
	if popup_on_right_edge:
		# Glued to the right edge of the screen, at the height of the swatch (kept on screen).
		pos = Vector2(screen.x - psize.x - UIPalette.PAD_L, r.position.y)
	pos.y = clampf(pos.y, UIPalette.PAD_L, maxf(UIPalette.PAD_L, screen.y - psize.y - UIPalette.PAD_L))
	_popup.popup(Rect2i(Vector2i(pos), Vector2i.ZERO))


## Wrapped, small-font tooltip (UITooltip).
func _make_custom_tooltip(for_text: String) -> Object:
	return UITooltip.make(self, for_text)


## The current color: a square with the skin's white frame look (ink outline, white border).
class _Swatch extends Control:
	var picker: UIColorPicker

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and picker:
			picker._open_popup()
			accept_event()

	func _make_custom_tooltip(for_text: String) -> Object:
		return UITooltip.make(self, for_text)

	func _draw() -> void:
		if picker == null:
			return
		var hover := mouse_filter != Control.MOUSE_FILTER_IGNORE and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
		var r := Rect2(Vector2.ZERO, size)
		# Outline, white frame, dark line, then the color: 1 art px each.
		var a := UISkin.SCALE
		draw_rect(r, UIPalette.OUTLINE)
		draw_rect(r.grow(-a), UIPalette.ACCENT if hover else UIPalette.TEXT)
		draw_rect(r.grow(-2 * a), UIPalette.OUTLINE)
		draw_rect(r.grow(-3 * a), picker.color)


## The palette grid: click a swatch to pick it; the current color gets a white frame.
class _Grid extends Control:
	var picker: UIColorPicker
	var _hover := -1

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE

	func _cell() -> int:
		return picker.swatch_size if picker else SWATCH

	func _get_minimum_size() -> Vector2:
		if picker == null:
			return Vector2.ZERO
		var n := UIColorPicker.palette_slots().size()
		var cols := picker.columns
		var rows := ceili(n / float(cols))
		return Vector2(cols * _cell() + 2, rows * _cell() + 2)

	func _index_at(p: Vector2) -> int:
		var c := Vector2i(((p - Vector2.ONE) / _cell()).floor())
		var i := c.y * picker.columns + c.x
		if c.x < 0 or c.y < 0 or c.x >= picker.columns or i >= UIColorPicker.palette_slots().size() \
				or UIColorPicker.is_empty_slot(UIColorPicker.palette_slots()[i]):
			return -1
		return i

	func _gui_input(event: InputEvent) -> void:
		if picker == null:
			return
		var mm := event as InputEventMouseMotion
		if mm:
			var h := _index_at(mm.position)
			if h != _hover:
				_hover = h
				queue_redraw()
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var i := _index_at(mb.position)
			if i >= 0:
				picker._pick(UIColorPicker.palette_slots()[i])
				accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
			_hover = -1
			queue_redraw()

	func _draw() -> void:
		if picker == null:
			return
		var pal := UIColorPicker.palette_slots()
		var c := _cell()
		draw_rect(Rect2(Vector2.ZERO, size), UIPalette.OUTLINE)
		var marked := Rect2()
		for i in pal.size():
			var r := Rect2(Vector2(1 + (i % picker.columns) * c, 1 + (i / picker.columns) * c), Vector2(c, c))
			if UIColorPicker.is_empty_slot(pal[i]):
				continue  # Rest of a short ramp's strip: nothing drawn, not clickable.
			draw_rect(r.grow(-1), pal[i])
			if Color(pal[i], picker.color.a).is_equal_approx(picker.color):
				marked = r
		if _hover >= 0:
			_frame(Rect2(Vector2(1 + (_hover % picker.columns) * c, 1 + (_hover / picker.columns) * c), Vector2(c, c)), UIPalette.ACCENT)
		if marked.has_area():
			_frame(marked, UIPalette.TEXT)

	## 1 art px frame INSIDE r (whole pixels, no centered line).
	func _frame(r: Rect2, col: Color) -> void:
		var a := UISkin.SCALE
		draw_rect(Rect2(r.position, Vector2(r.size.x, a)), col)
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - a), Vector2(r.size.x, a)), col)
		draw_rect(Rect2(r.position, Vector2(a, r.size.y)), col)
		draw_rect(Rect2(r.position + Vector2(r.size.x - a, 0), Vector2(a, r.size.y)), col)


## Title bar of the compact popup: drag it to move the window (kept on screen).
class _DragBar extends Label:
	var picker: UIColorPicker
	var _dragging := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_MOVE

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			accept_event()
		var mm := event as InputEventMouseMotion
		if mm and _dragging and picker._popup:
			var p := picker._popup
			var screen := picker.get_viewport().get_visible_rect().size
			var pos := Vector2(p.position) + mm.relative
			pos.x = clampf(pos.x, 0.0, maxf(0.0, screen.x - p.size.x))
			pos.y = clampf(pos.y, 0.0, maxf(0.0, screen.y - p.size.y))
			p.position = Vector2i(pos.round())
			accept_event()

	func _make_custom_tooltip(for_text: String) -> Object:
		return UITooltip.make(self, for_text)
