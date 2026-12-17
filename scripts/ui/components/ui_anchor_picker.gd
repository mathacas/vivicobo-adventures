@tool
class_name UIAnchorPicker
extends Button
## Anchor point picker: a 3x3 grid of little squares (0 top-left, 1 top, 2 top-right ... 4 center
## ... 8 bottom-right). The chosen one is painted (YELLOW); a click on a square chooses it. Tool /
## debug component (HUD menu: where the minimap sits on the screen, where the clock, the party and
## the zoom buttons sit on the minimap).
## Keyboard / gamepad (UIFocusCursor): A on it starts choosing (the GRAB edit kind: the directions
## move a white frame between the squares), A chooses, B leaves it as it was.
## Look: INK backing, SHADE squares (hover: MUTED), the chosen one YELLOW; disabled = all dimmed.
##   picker.point = 4                   # set from code: no signal
##   picker.point_selected.connect(func(p: int) -> void: clock.anchor_point = p)

## The user chose point `p` (0..8).
signal point_selected(p: int)

## Names of the points (tooltips, tests).
const NAMES := ["Top left", "Top", "Top right", "Left", "Center", "Right", "Bottom left", "Bottom", "Bottom right"]

## The chosen point (0..8). Setting it never emits.
@export_range(0, 8, 1) var point := 4:
	set(value):
		point = clampi(value, 0, 8)
		_cursor = point
		_sync_tip()
		queue_redraw()
## One square (art px) and the gap between squares.
@export var cell := Vector2i(5, 3):
	set(value):
		cell = value.maxi(1)
		_resize()
const GAP := 1
## Backing around the squares (px).
const BORDER := 1

var _cursor := 4  # the square framed while choosing with keys / gamepad
var _choosing := false
var _hover := -1
var _mouse_pressed := false


func _init() -> void:
	focus_mode = Control.FOCUS_NONE  # The cursor grants focus while a menu is driven by keys.
	flat = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed", &"focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pressed.connect(_on_pressed)
	if UISkin.flat and cell == Vector2i(5, 3):
		cell = Vector2i(6, 4)  # A skin: cells big enough to aim at (the pixel size stays 5x3).
	_resize()
	_sync_tip()


## Size of the whole grid (art px).
func grid_size() -> Vector2i:
	return cell * 3 + Vector2i.ONE * (2 * GAP + 2 * BORDER)


## The square of point `p` (local rect).
func cell_rect(p: int) -> Rect2i:
	return Rect2i(Vector2i(BORDER, BORDER) + Vector2i(p % 3, p / 3) * (cell + Vector2i.ONE * GAP), cell)


## The point under local position `at` (-1 = none: the backing).
func point_at(at: Vector2) -> int:
	for p in 9:
		if Rect2(cell_rect(p)).grow(0.5).has_point(at):
			return p
	return -1


# --- The cursor's GRAB edit (UIFocusCursor.EditKind.GRAB) ---

func nav_grabbed() -> bool:
	return _choosing


func nav_step(dir: Vector2i) -> void:
	var c := Vector2i(_cursor % 3, _cursor / 3) + dir
	_cursor = clampi(c.y, 0, 2) * 3 + clampi(c.x, 0, 2)
	queue_redraw()


func nav_cancel() -> void:
	_choosing = false
	_cursor = point
	queue_redraw()


# --- Input ---

func _on_pressed() -> void:
	if _mouse_pressed:
		_mouse_pressed = false
		return  # A click chose in _gui_input.
	if _choosing:
		_choosing = false
		_choose(_cursor)  # A chooses the framed square.
	else:
		_choosing = true  # A starts choosing.
		_cursor = point
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_mouse_pressed = true
			var p := point_at(mb.position)
			if p >= 0:
				_choosing = false
				_choose(p)
	elif event is InputEventMouseMotion:
		var p := point_at((event as InputEventMouseMotion).position)
		if p != _hover:
			_hover = p
			queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = -1
		queue_redraw()
	elif what == NOTIFICATION_FOCUS_EXIT and _choosing:
		nav_cancel()


func _choose(p: int) -> void:
	var changed := p != point
	point = p
	if changed:
		point_selected.emit(p)


# --- Look ---

func _resize() -> void:
	custom_minimum_size = Vector2(grid_size())
	queue_redraw()


func _sync_tip() -> void:
	var own: String = get_meta(&"own_tip", "")
	tooltip_text = ("%s\n%s" % [own, "Anchor: " + NAMES[point]]) if own != "" else "Anchor: " + NAMES[point]


## The tooltip's first line (the point's name is added below it).
func set_tip(tip: String) -> void:
	set_meta(&"own_tip", tip)
	_sync_tip()


func _draw() -> void:
	if UISkin.flat:
		_draw_skin()
		return
	var dim := 0.5 if disabled else 1.0
	draw_rect(Rect2(Vector2.ZERO, Vector2(grid_size())), Color(UIPalette.OUTLINE, dim))
	for p in 9:
		var col := UIPalette.SURFACE_RAISED
		if p == point:
			col = UIPalette.SELECTED
		elif p == _hover and not disabled:
			col = UIPalette.BORDER
		draw_rect(Rect2(cell_rect(p)), Color(col, dim))
	if _choosing:
		var r := Rect2(cell_rect(_cursor)).grow(1)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), UIPalette.TEXT)
		draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), UIPalette.TEXT)
		draw_rect(Rect2(r.position, Vector2(1, r.size.y)), UIPalette.TEXT)
		draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), UIPalette.TEXT)


## A skin (rule 79): a white backing with a thin line and nine crisp cells (radius 1: rounder cells
## read as blobs at this size), the chosen one in the accent.
func _draw_skin() -> void:
	var dim := float(UISkin.flat.call(&"tok", &"disabled_alpha", 0.45)) if disabled else 1.0
	var small := mini(2, int(UISkin.flat.call(&"tok", &"radius_small", 4)))
	var back: StyleBox = UISkin.flat.call(&"box", Color(UIPalette.SURFACE, dim), Color(UIPalette.BORDER, dim), 1, small)
	draw_style_box(back, Rect2(Vector2.ZERO, Vector2(grid_size())))
	var cell_r := 1
	for p in 9:
		var col: Color = UISkin.flat.call(&"tok", &"toggle_off_color", UIPalette.BORDER)
		if p == point:
			col = UIPalette.SELECTED
		elif p == _hover and not disabled:
			col = UIPalette.TEXT_MUTED
		draw_style_box(UISkin.flat.call(&"box", Color(col, dim), Color(0, 0, 0, 0), 0, cell_r), Rect2(cell_rect(p)))
	if _choosing:
		var ring: StyleBox = UISkin.flat.call(&"box", Color(0, 0, 0, 0), UIPalette.ACCENT, 1, cell_r + 1)
		draw_style_box(ring, Rect2(cell_rect(_cursor)).grow(1))
