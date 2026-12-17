class_name UISketchPad
extends Control
## Draw over a picture in whole pixels (docs/arquitetura.md rule 68, the bug reporter): the image
## at `zoom` (1 = sharp, its real pixels; 0.5 = the whole picture as an overview), the strokes kept in
## IMAGE px. Left button draws (or erases: `eraser`), right button takes the last stroke back (undo),
## middle button drags the picture inside a ScrollContainer. No smoothing: every stroke is a
## Bresenham line of `pen_width` px squares.
## Stamp (`stamp` on): a left click puts a numbered disc and, held, drags it (on an existing stamp:
## drags THAT one; a "move" step, so Undo puts it back); 1, 2, 3...: the smallest number not on the
## picture, so taking one off never renumbers the rest), a right click ON a stamp takes it off (off
## a stamp: undo). Discs are whole pixels in the Paleta Vivi (the pen snapped to it, INK rim, a 3x5
## digit font), drawn above the strokes and baked into flattened(). Undo takes back stamps too.
## The input image is never changed: flattened() hands a copy with the strokes on it.
## Pen colours: PEN_COLORS (tool colours for contrast, not the game palette); red is the default.
## DS: "Desenho sobre imagem" (Componentes > Retorno e estado). Vitrine: the "Desenho" card.

## The strokes changed (a stroke drawn or taken back, clear, a new image).
signal changed
## A stamp was put down (the dialog adds the line "N. " to its text).
signal stamp_placed(number: int)

## Stamp disc diameter (image px) up to 99; 100 and up use STAMP_BIG.
const STAMP_SIZE := 11
const STAMP_BIG := 15
## 3x5 digits, one string of 15 bits per digit (rows top to bottom).
const DIGITS: Array[String] = ["111101101101111", "010110010010111", "111001111100111", "111001111001111",
		"101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111",
		"111101111001111"]

## Tool pens, in the order the colour row shows them (red first: the default).
const PEN_COLORS: Array[Color] = [Color8(255, 34, 34), Color8(255, 221, 26), Color8(41, 128, 255),
		Color8(46, 217, 77), Color8(255, 255, 255), Color8(0, 0, 0)]
const PEN_NAMES: Array[String] = ["Red", "Yellow", "Blue", "Green", "White", "Black"]

## The picture to draw on (never changed; a copy is drawn on). Setting it clears the strokes.
var image: Image:
	set(v):
		image = v
		strokes.clear()
		_rebuild()
		update_minimum_size()
## Screen px per image px: a whole number (1 = the real pixels, sharp), or 1/n (0.5, 0.33...: an
## overview that skips pixels). Drawing is always in IMAGE px. With `snap_zoom` off, any value
## above 0 is kept as is (the owner picks the steps, e.g. a kit scaled by its UI frame).
@export var zoom := 1.0:
	set(v):
		if snap_zoom:
			zoom = 1.0 / maxi(roundi(1.0 / maxf(v, 0.01)), 2) if v < 1.0 else float(maxi(roundi(v), 1))
		else:
			zoom = maxf(v, 0.01)
		update_minimum_size()
		queue_redraw()
## On (the default): `zoom` snaps to a whole number or 1/n. Off: any zoom (the owner snaps it).
@export var snap_zoom := true
## The pen of the next stroke.
@export var pen_color := PEN_COLORS[0]
## Pen / eraser squares in image px (1 and 2 on a 360 px tall picture; the owner scales them up for
## a bigger capture). Widths 1 and 2 start at the pointer; wider ones are centred on it.
@export_range(1, 32, 1) var pen_width := 1:
	set(v):
		pen_width = clampi(v, 1, 32)
## Eraser: the next strokes bring the picture's own pixels back (in `pen_width` squares).
@export var eraser := false
## Stamp: a click puts a numbered disc instead of drawing (wins over the eraser).
@export var stamp := false
## Off = only shows the picture (no drawing).
@export var editable := true
## The history, in order. A stroke: {color: Color, width: int, erase: bool, points: PackedVector2Array
## (image px)}; a stamp: {kind = &"stamp", number, at: Vector2 (image px), color}; taking one off:
## {kind = &"unstamp", number}. Undo pops the last entry, whatever it is.
var strokes: Array[Dictionary] = []

var _canvas: Image  # image + strokes
var _original: Image  # the image in the canvas' format (the eraser copies from it)
var _panning := false
var _tex: ImageTexture
var _drawing := false
var _dragging_stamp := 0  # The stamp held by the pointer (0 = none).
var _grab_offset := Vector2.ZERO  # Where the stamp was grabbed, from its centre (it never jumps).


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_NONE


func _get_minimum_size() -> Vector2:
	return (Vector2(image.get_size()) * zoom).floor() if image else Vector2.ZERO


## Takes the last stroke back.
func undo() -> void:
	if strokes.is_empty():
		return
	_drawing = false
	_dragging_stamp = 0
	strokes.pop_back()
	_rebuild()
	changed.emit()


## Takes every stroke back.
func clear() -> void:
	if strokes.is_empty():
		return
	_drawing = false
	_dragging_stamp = 0
	strokes.clear()
	_rebuild()
	changed.emit()


## The picture with the strokes on it (a copy; null without an image).
func flattened() -> Image:
	return _canvas.duplicate() as Image if _canvas else null


## Starts a stroke at `p` (image px) with the current pen.
func begin_stroke(p: Vector2) -> void:
	if _canvas == null:
		return
	var q := p.floor()
	strokes.append({color = pen_color, width = pen_width, erase = eraser, points = PackedVector2Array([q])})
	_plot_line(q, q, pen_color, pen_width, eraser)
	_drawing = true
	_tex.update(_canvas)
	queue_redraw()


## Goes on with the open stroke to `p` (image px).
func extend_stroke(p: Vector2) -> void:
	if not _drawing or strokes.is_empty():
		return
	var s: Dictionary = strokes[-1]
	var pts: PackedVector2Array = s.points
	var q := p.floor()
	if pts[-1] == q:
		return
	_plot_line(pts[-1], q, s.color, s.width, s.get("erase", false))
	pts.append(q)
	s.points = pts
	_tex.update(_canvas)
	queue_redraw()


## Ends the open stroke.
func end_stroke() -> void:
	if _drawing:
		_drawing = false
		if not stamps().is_empty():
			_rebuild()  # The stamps back on top of the new stroke.
		changed.emit()


## Puts a stamp at `p` (image px) with the smallest free number; returns it (0 without an image).
func place_stamp(p: Vector2) -> int:
	if _canvas == null:
		return 0
	var n := next_stamp_number()
	strokes.append({kind = &"stamp", number = n, at = p.floor(), color = pen_color})
	_rebuild()
	changed.emit()
	stamp_placed.emit(n)
	return n


## Takes stamp `n` off (undo puts it back). The others keep their numbers.
func remove_stamp(n: int) -> void:
	if not stamps().has(n):
		return
	strokes.append({kind = &"unstamp", number = n})
	_rebuild()
	changed.emit()


## Press in Stamp: on a stamp = grab it (a "move" step); elsewhere = a new stamp, grabbed. Then
## drag_stamp_to() while the button is held and end_stamp_drag() on release. Returns its number.
func begin_stamp_drag(p: Vector2) -> int:
	if _canvas == null:
		return 0
	var hit := stamp_at(p)
	if hit > 0:
		var at: Vector2 = stamps()[hit].at
		strokes.append({kind = &"move", number = hit, at = at, from = at})
		_grab_offset = at - p.floor()
	else:
		hit = place_stamp(p)
		_grab_offset = Vector2.ZERO
	_dragging_stamp = hit
	return hit


## The grabbed stamp follows the pointer (image px, whole).
func drag_stamp_to(p: Vector2) -> void:
	if _dragging_stamp == 0 or strokes.is_empty():
		return
	var at := (p.floor() + _grab_offset).clamp(Vector2.ZERO, Vector2(_canvas.get_size() - Vector2i.ONE))
	var s: Dictionary = strokes[-1]
	if s.at == at:
		return
	s.at = at
	_rebuild()


## Lets the stamp go where it is. A grab that did not move leaves no step (nothing to undo).
func end_stamp_drag() -> void:
	if _dragging_stamp == 0:
		return
	_dragging_stamp = 0
	var s: Dictionary = strokes[-1] if not strokes.is_empty() else {}
	if s.get("kind") == &"move" and s.at == s.from:
		strokes.pop_back()
	changed.emit()


## The stamps on the picture now: number -> {at, color, ...} (moves applied).
func stamps() -> Dictionary:
	var out := {}
	for s: Dictionary in strokes:
		match s.get("kind", &"line"):
			&"stamp":
				out[s.number] = s
			&"unstamp":
				out.erase(s.number)
			&"move":
				if out.has(s.number):
					var moved := (out[s.number] as Dictionary).duplicate()
					moved.at = s.at
					out[s.number] = moved
	return out


## The smallest number no stamp on the picture has.
func next_stamp_number() -> int:
	var used := stamps()
	var n := 1
	while used.has(n):
		n += 1
	return n


## The stamp under `p` (image px), 0 = none (the newest wins where two overlap).
func stamp_at(p: Vector2) -> int:
	var found := 0
	var all := stamps()
	for n: int in all:
		var at: Vector2 = all[n].at
		var r := stamp_size(n) / 2 + 1
		if absf(p.x - at.x) <= r and absf(p.y - at.y) <= r:
			found = n
	return found


## Disc diameter of stamp `n` (image px, odd: it centres on a pixel).
static func stamp_size(n: int) -> int:
	return STAMP_SIZE if n < 100 else STAMP_BIG


func _gui_input(event: InputEvent) -> void:
	if not editable or _canvas == null:
		return
	var mb := event as InputEventMouseButton
	if mb:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if stamp:
				if mb.pressed:
					begin_stamp_drag(_to_image(mb.position))
				else:
					end_stamp_drag()
			elif mb.pressed:
				begin_stroke(_to_image(mb.position))
			else:
				end_stroke()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			end_stroke()
			var hit := stamp_at(_to_image(mb.position)) if stamp else 0
			if hit > 0:
				remove_stamp(hit)
			else:
				undo()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed  # Middle button held: drag the picture (inside a ScrollContainer).
			accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm and _panning:
		var sc := get_parent() as ScrollContainer
		if sc:
			sc.scroll_horizontal -= int(mm.relative.x)
			sc.scroll_vertical -= int(mm.relative.y)
		accept_event()
		return
	if mm and _dragging_stamp > 0:
		drag_stamp_to(_to_image(mm.position))
		accept_event()
		return
	if mm and _drawing:
		extend_stroke(_to_image(mm.position))
		accept_event()


func _to_image(local: Vector2) -> Vector2:
	var p := (local / zoom).floor()
	return p.clamp(Vector2.ZERO, Vector2(_canvas.get_size() - Vector2i.ONE))


func _draw() -> void:
	if _tex:
		draw_texture_rect(_tex, Rect2(Vector2.ZERO, (Vector2(_canvas.get_size()) * zoom).floor()), false)


## The canvas again: the image + every stroke.
func _rebuild() -> void:
	if image == null:
		_canvas = null
		_tex = null
		queue_redraw()
		return
	_canvas = image.duplicate() as Image
	if _canvas.is_compressed():
		_canvas.decompress()
	if _canvas.get_format() != Image.FORMAT_RGBA8:
		_canvas.convert(Image.FORMAT_RGBA8)
	_original = _canvas.duplicate() as Image
	for s: Dictionary in strokes:
		if s.has("kind"):
			continue  # Stamps go on top, below.
		var pts: PackedVector2Array = s.points
		for i in pts.size():
			_plot_line(pts[maxi(i - 1, 0)], pts[i], s.color, s.width, s.get("erase", false))
	var all := stamps()
	var numbers := all.keys()
	numbers.sort()
	for n: int in numbers:
		_draw_stamp(Vector2i(all[n].at), n, all[n].color)
	if _tex == null or Vector2i(_tex.get_size()) != _canvas.get_size():
		_tex = ImageTexture.create_from_image(_canvas)
	else:
		_tex.update(_canvas)
	queue_redraw()


## Stamp `n` centred on pixel `at`: a disc of the pen snapped to the Paleta Vivi, a 1 px INK rim and
## the number (3x5 digits, 1 px apart) in INK or WHITE, whichever reads on the disc.
func _draw_stamp(at: Vector2i, n: int, pen: Color) -> void:
	var fill := UIPalette.snap(pen)
	var ink := UIPalette.INK if fill.get_luminance() > 0.5 else UIPalette.WHITE
	var rad := stamp_size(n) / 2
	var size := _canvas.get_size()
	for dy in range(-rad - 1, rad + 2):
		for dx in range(-rad - 1, rad + 2):
			var d2 := dx * dx + dy * dy
			var c: Color
			if d2 <= rad * rad + rad:
				c = fill
			elif d2 <= (rad + 1) * (rad + 1) + rad + 1:
				c = UIPalette.INK
			else:
				continue
			var q := at + Vector2i(dx, dy)
			if q.x >= 0 and q.y >= 0 and q.x < size.x and q.y < size.y:
				_canvas.set_pixelv(q, c)
	var text := str(n)
	var left := at.x - (text.length() * 4 - 1) / 2
	for i in text.length():
		var bits: String = DIGITS[int(text[i])]
		for row in 5:
			for col in 3:
				if bits[row * 3 + col] == "1":
					var q := Vector2i(left + i * 4 + col, at.y - 2 + row)
					if q.x >= 0 and q.y >= 0 and q.x < size.x and q.y < size.y:
						_canvas.set_pixelv(q, ink)


## A Bresenham line from `a` to `b` (image px), each point a `w` x `w` square (`erase`: the picture's
## own pixels there instead of the colour).
func _plot_line(a: Vector2, b: Vector2, c: Color, w: int, erase := false) -> void:
	var x0 := int(a.x)
	var y0 := int(a.y)
	var x1 := int(b.x)
	var y1 := int(b.y)
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var size := _canvas.get_size()
	while true:
		var sq := Rect2i(Vector2i(x0, y0) - Vector2i.ONE * ((w - 1) >> 1), Vector2i(w, w)).intersection(Rect2i(Vector2i.ZERO, size))
		if erase:
			_canvas.blit_rect(_original, sq, sq.position)
		else:
			_canvas.fill_rect(sq, c)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
