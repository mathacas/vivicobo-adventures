@tool
class_name UIFxGrid
extends Container
## The ONE grid of a UIFxBlock (docs/design-system.md, "Layout de painel"): rows of 2 parameters,
## 4 columns of FIXED width `label | control | label | control` (the control = track | value |
## − + slot), so tracks and values line up from top to bottom and from block to block (the panel
## gives every block the same widths: UIFxBlock.align). A child with the meta "fx_full" takes a
## whole row (choice rows, dividers, the Advanced header); every other child is one cell, in
## order. Row height = its tallest cell; cells are centered in it and keep their own size.
## Overlay: a child with the meta "fx_overlay" = [top, bottom] controls is not a cell: it sits
## in the − + slot of those two rows (or, sliders with no track, at the end of their track room),
## centered between them (the Keep proportion lock, a list item's X).

## Widths of the 4 columns (base px). 0 = the widest cell of that column.
@export var columns := PackedInt32Array([0, 0, 0, 0]):
	set(value):
		columns = value
		queue_sort()
		update_minimum_size()

const H_SEP := UIPalette.GRID_GAP
const V_SEP := UIPalette.SPACE_M


func _init() -> void:
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN


## Width of column `i`: the fixed one, or the widest cell in it.
func column_width(i: int) -> int:
	if columns[i] > 0:
		return columns[i]
	return widest(i)


## The widest cell of column `i` (what UIFxBlock.align compares between blocks).
func widest(i: int) -> int:
	var w := 0
	for row in _rows():
		if row is Array and i < row.size() and row[i] != null:
			w = maxi(w, ceili((row[i] as Control).get_combined_minimum_size().x))
	return w


## Children in rows: an Array of 4 cells (null = empty), or the full-row Control itself.
func _rows() -> Array:
	var rows := []
	var cur := []
	for c in get_children():
		var ctl := c as Control
		if ctl == null or ctl.has_meta(&"fx_overlay"):
			continue
		if ctl.has_meta(&"fx_full"):
			if not cur.is_empty():
				rows.append(_pad(cur))
				cur = []
			if ctl.visible:
				rows.append(ctl)
			continue
		cur.append(ctl)
		if cur.size() == 4:
			rows.append(cur)
			cur = []
	if not cur.is_empty():
		rows.append(_pad(cur))
	# A row whose cells are all hidden (a folded Advanced) takes no room.
	return rows.filter(func(r: Variant) -> bool:
		return r is Control or (r as Array).any(func(c: Variant) -> bool: return c != null and (c as Control).visible))


func _pad(cells: Array) -> Array:
	while cells.size() < 4:
		cells.append(null)
	return cells


## Width of the cells: only the columns some row uses (a block with one parameter per row is
## half as wide; the columns it has still line up with the other blocks).
func _cells_width() -> int:
	var used := 0
	for row in _rows():
		if row is Array:
			for i in 4:
				if row[i] != null and not (row[i] as Control).has_meta(&"fx_spacer"):
					used = maxi(used, i + 1)
	var w := H_SEP * maxi(used - 1, 0)
	for i in used:
		w += column_width(i)
	return w


func _row_height(row: Variant) -> int:
	if row is Control:
		return ceili((row as Control).get_combined_minimum_size().y)
	var h := 0
	for c in row:
		if c != null:
			h = maxi(h, ceili((c as Control).get_combined_minimum_size().y))
	return h


func _get_minimum_size() -> Vector2:
	var rows := _rows()
	var w := _cells_width()
	var h := 0
	for r in rows:
		if r is Control:
			w = maxi(w, ceili((r as Control).get_combined_minimum_size().x))
		h += _row_height(r)
	h += _v_sep() * maxi(rows.size() - 1, 0)
	return Vector2(w, h)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_sort()


## A skin's rows (theme UIFxGrid > align_end = 1; rule 79): label on the left, every control at the
## right end of its column (a switch lines up with the sliders' − +). Pixel: at the column start.
var end_aligned: bool:
	get:
		return UISkin.flat != null and has_theme_constant(&"align_end", &"UIFxGrid") \
				and get_theme_constant(&"align_end", &"UIFxGrid") == 1


func _sort() -> void:
	var xs: Array[int] = []
	var x := 0
	for i in 4:
		xs.append(x)
		x += column_width(i) + H_SEP
	var y := 0
	var last_col := _last_control_col()
	for r in _rows():
		var h := _row_height(r)
		if r is Control:
			var c := r as Control
			var ms := c.get_combined_minimum_size()
			var fill := c.size_flags_horizontal & Control.SIZE_FILL and not (c.size_flags_horizontal & Control.SIZE_SHRINK_BEGIN)
			fit_child_in_rect(c, Rect2(0, y, size.x if fill else ms.x, h))
		else:
			for i in 4:
				var c: Control = r[i]
				if c == null:
					continue
				var ms := c.get_combined_minimum_size()
				var cx := xs[i]
				if i % 2 == 1 and end_aligned:  # A control shorter than its column hugs its right end.
					cx += column_width(i) - int(ms.x)
					if i == last_col:  # ... and the last column ends where the grid ends (the X's margin).
						cx += maxi(0, int(size.x) - _cells_width())
				fit_child_in_rect(c, Rect2(cx, y + floorf((h - ms.y) / 2.0), ms.x, ms.y))
		y += h + _v_sep()
	for c in get_children():
		if c is Control and (c as Control).has_meta(&"fx_overlay"):
			_place_overlay(c as Control)


## The lock between Width and Height (no track: in the free track room, by the fields) or a
## list item's X (in its − + slot), centered between the two rows.
func _place_overlay(c: Control) -> void:
	var pair: Array = c.get_meta(&"fx_overlay")
	var top := pair[0] as Control
	var bottom := pair[1] as Control
	if top == null or bottom == null:
		return
	var ms := c.get_combined_minimum_size()
	var mid: float = (top.position.y + bottom.position.y + bottom.size.y) / 2.0
	var x: float
	if top is UISlider and not (top as UISlider).show_track:
		# Sliders with no track (Width / Height): at the right end of the free track room.
		x = top.position.x + (top as UISlider).track_end() - ms.x
	else:
		var slot_x: float = top.position.x + top.size.x - UIStepButtons.width()
		x = slot_x + (UIStepButtons.width() - ms.x) / 2.0
	fit_child_in_rect(c, Rect2(floorf(x), floorf(mid - ms.y / 2.0), ms.x, ms.y))


## Room between rows: V_SEP, or a skin's (theme UIFxGrid > v_separation; rule 79: airier rows).
func _v_sep() -> int:
	if UISkin.flat != null and has_theme_constant(&"v_separation", &"UIFxGrid"):
		return get_theme_constant(&"v_separation", &"UIFxGrid")
	return V_SEP


## The rightmost control column some row uses (1 or 3).
func _last_control_col() -> int:
	var last := 1
	for row in _rows():
		if row is Array and row[3] != null and not (row[3] as Control).has_meta(&"fx_spacer"):
			last = 3
	return last
