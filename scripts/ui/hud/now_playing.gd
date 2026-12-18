class_name NowPlaying
extends PanelContainer
## Now-playing card at the top right (human): music note, station name, "title — artist". A text
## wider than the box scrolls like a marquee (pause at the start, then one seamless lap, repeat).
## Listens to the Radio (group Radio.GROUP); pops in on every station / track change (Disney:
## anticipation squash, overshoot, settle). Same paper card as CleanHud (HudStyle).

const TEXT_W := 300.0        ## visible width of the scrolling line
const SPEED := 70.0          ## marquee px/s
const PAUSE := 1.6           ## s held at the start of each lap
const GAP := 56.0            ## px between the end of the text and its repeat
const STAY := 4.0            ## s on screen after each pop (human: keep the UI clean)
const FADE := 0.45           ## s of the fade-out (ease-in shrink + alpha)

var _radio: Radio
var _station: Label
var _clip: Control
var _line: Label
var _line2: Label            ## the repeat that follows the text round the marquee
var _note: Control
var _scroll := 0.0
var _hold := PAUSE
var _tween: Tween
var _t := 0.0
var _stay := 0.0             ## s left before the fade-out starts (<= 0: fading or hidden)
var _shown := false         ## on screen (popping or holding), not fading


func _init() -> void:
	name = "NowPlaying"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ps := HudStyle.paper(24, 20, 12)
	add_theme_stylebox_override(&"panel", ps)
	var row := HudStyle.stack(false, 12)
	add_child(row)
	_note = _NoteIcon.new()
	_note.custom_minimum_size = Vector2(40, 40)
	_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_note)
	var col := HudStyle.stack(true, 0)
	row.add_child(col)
	_station = HudStyle.body("", 15, HudStyle.PURPLE, 700)
	col.add_child(_station)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.custom_minimum_size = Vector2(TEXT_W, 26)
	col.add_child(_clip)
	_line = HudStyle.body("", 19, HudStyle.INK, 600)
	_line2 = HudStyle.body("", 19, HudStyle.INK, 600)
	_clip.add_child(_line)
	_clip.add_child(_line2)
	scale = Vector2.ZERO  # hidden until the radio says what plays


func _ready() -> void:
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(HudStyle.SAFE))  # bottom right (human)


func _process(delta: float) -> void:
	_t += delta
	if _radio == null:
		_radio = get_tree().get_first_node_in_group(Radio.GROUP) as Radio
		if _radio:
			_radio.changed.connect(show_track)
			var n := _radio.now()
			show_track(n.station, n.title, n.artist, n.off)
	pivot_offset = Vector2(size.x, size.y)  # grows out of the bottom-right corner
	_marquee(delta)
	if _shown:
		_stay -= delta
		if _stay <= 0.0:
			_fade_out()
	_note.rotation = sin(_t * 2.2) * 0.08  # a small sway, like it hums along


## Also used by tests / renders directly.
func show_track(station: String, title: String, artist: String, off := false) -> void:
	_note.set(&"muted", off)
	_note.queue_redraw()
	_station.text = station.to_upper()
	var text := title
	if artist != "" and title != "":
		text = "%s — %s" % [title, artist]
	if off:
		text = "Sem música"
	elif text == "":
		text = "Sem músicas ainda"
	_line.text = text
	_line2.text = text
	_line.size = _line.get_minimum_size()
	_line2.size = _line2.get_minimum_size()
	_scroll = 0.0
	_hold = PAUSE
	# a marquee gets one full lap (pause + scroll) before the fade
	var w := _line.get_minimum_size().x
	_stay = maxf(STAY, PAUSE + (w + GAP) / SPEED + 1.0) if w > TEXT_W else STAY
	_pop()


func _marquee(delta: float) -> void:
	var w := _line.get_minimum_size().x
	var scrolling := w > TEXT_W
	_line2.visible = scrolling
	if not scrolling:
		_line.position = Vector2.ZERO
		return
	var lap := w + GAP
	if _hold > 0.0:
		_hold -= delta
	else:
		_scroll += SPEED * delta * clampf(0.25 + _scroll / 40.0, 0.25, 1.0)  # ease into motion after the pause
		if _scroll >= lap:
			_scroll = 0.0
			_hold = PAUSE
	var x := -_scroll
	_line.position = Vector2(roundf(x), 0.0)
	_line2.position = Vector2(roundf(x + lap), 0.0)


## Pop: anticipation squash, then overshoot and settle (first show grows from nothing).
func _pop() -> void:
	var was_out := not _shown and (scale.x < 0.5 or modulate.a < 0.5)
	_shown = true
	if _tween:
		_tween.kill()  # also stops a fade half way: it pops back from where it is, no flicker
	_tween = create_tween()
	if was_out:
		modulate.a = 1.0
		_tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.45).from(Vector2(0.4, 0.4)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	_tween.tween_property(self, "scale", Vector2(1.04, 0.9), 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "modulate:a", 1.0, 0.08)
	_tween.tween_property(self, "scale", Vector2(0.97, 1.06), 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# the note hops: squash, stretch, settle
	var nt := create_tween()
	nt.tween_property(_note, "scale", Vector2(1.2, 0.8), 0.08).set_ease(Tween.EASE_IN)
	nt.tween_property(_note, "scale", Vector2(0.88, 1.18), 0.12).set_ease(Tween.EASE_OUT)
	nt.tween_property(_note, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Leave: a small anticipation lift, then shrink toward the corner and fade (ease-in).
func _fade_out() -> void:
	_shown = false
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2(1.03, 1.03), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2(0.82, 0.82), FADE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "modulate:a", 0.0, FADE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## A beamed pair of eighth notes in a lavender disc, drawn in code (no icon file).
class _NoteIcon extends Control:
	var muted := false  ## "Rádio desligado": soft note with a slash

	func _ready() -> void:
		pivot_offset = custom_minimum_size * 0.5
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := custom_minimum_size
		draw_circle(s * 0.5, s.x * 0.5, HudStyle.LAVENDER, true, -1.0, true)
		var c := HudStyle.INK_SOFT if muted else HudStyle.PURPLE
		var h1 := Vector2(s.x * 0.36, s.y * 0.68)
		var h2 := Vector2(s.x * 0.66, s.y * 0.62)
		var r := s.x * 0.1
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for h: Vector2 in [h1, h2]:
			draw_circle(h, r, c, true, -1.0, true)
		var top1 := Vector2(h1.x + r * 0.85, s.y * 0.3)
		var top2 := Vector2(h2.x + r * 0.85, s.y * 0.24)
		draw_line(Vector2(h1.x + r * 0.85, h1.y), top1, c, 2.5, true)
		draw_line(Vector2(h2.x + r * 0.85, h2.y), top2, c, 2.5, true)
		draw_line(top1, top2, c, 5.0, true)
		if muted:
			var m := s * 0.2
			draw_line(m, s - m, HudStyle.LAVENDER, 7.0, true)  # gap under the slash
			draw_line(m, s - m, HudStyle.PEACH, 3.5, true)
