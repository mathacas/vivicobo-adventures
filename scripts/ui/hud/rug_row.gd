class_name RugRow
extends Control
## "Tapete" sub-row of the room card, shown while the robot is on a rug. Indented like the dirt-kind rows:
## the name on the left, "Lavar" / "Secar" / "Limpo!" and the percent right-aligned, then the dirt bar with a
## subtle tick between wash passes (2 passes = 1 tick, 3 = 2). Read-only over Rug.
## The bar only goes forward inside a pass: each sub-step (soaped, scrubbed, rinsed) latches its maximum,
## the pass value is their mean, and it never passes the next tick until the next pass starts
## (passes_done changes). The bar is the washing only; once the rug is clean and soaked (stage "secar") the same
## slot shows a separate, whole drying bar ("Secar", no ticks); "Limpo!" pops.

const H := 46.0
const INDENT := 14.0

var _inner: VBoxContainer
var _name: Label
var _state: Label
var _bar: Control
var _frac := 0.0          ## what the bar shows (monotonic within a pass)
var _ticks := 0
var _drying := false
var _pass_idx := -1       ## passes_done the latches belong to
var _soap := 0.0
var _scrub := 0.0
var _rinse := 0.0
var _soak0 := 0.0
var _dry := 0.0
var _label := ""
var _shown: Rug
var _h := 0.0
var _hv := 0.0
var _open := false


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 0.0
	_inner = HudStyle.stack(true, 4)
	_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inner.offset_top = 6
	_inner.offset_left = INDENT
	add_child(_inner)
	var top := HudStyle.stack(false, 8)
	_inner.add_child(top)
	_name = HudStyle.body("TAPETE", 15, HudStyle.INK_SOFT, 700)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.clip_text = true
	top.add_child(_name)
	_state = HudStyle.body("", 15, HudStyle.INK, 700)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_state)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 12)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	_inner.add_child(_bar)


## Call every frame with the rug under the robot (null = none).
func track(rug: Rug, delta: float) -> void:
	if rug != null:
		_update(rug)
	_open = rug != null
	# spring toward the target height: overshoots a hair when opening, eases shut
	var target := H if _open else 0.0
	_hv += (260.0 * (target - _h) - 22.0 * _hv) * delta
	_h = maxf(_h + _hv * delta, 0.0)
	custom_minimum_size.y = _h
	_inner.modulate.a = clampf(_h / H, 0.0, 1.0)
	visible = _h > 0.5 or _open


func _update(rug: Rug) -> void:
	if rug != _shown:  # another rug (or none before): start the view over
		_shown = rug
		reset_view()
	var ws := rug.wash_state()
	var total := maxi(int(ws["total"]), 1)
	var done := int(ws["done"])
	var stage: StringName = rug.call("stage") if rug.has_method("stage") else &"molhado"
	if done < _pass_idx:  # the rug was reset
		reset_view()
	if done != _pass_idx:  # a new pass: the latches start over (the bar sits on the tick until soaping starts)
		_pass_idx = done
		_soap = 0.0
		_scrub = 0.0
		_rinse = 0.0
	if rug.has_method("pass_progress"):
		var pp: Dictionary = rug.call("pass_progress")
		# scrub / rinse are shares of the soaped / scrubbed area: noisy while that area is a few texels, so the
		# bar uses absolute shares (soap, soap*scrub, soap*scrub*rinse) and ignores a trace of soap
		var sp := float(pp.get("soap", 0.0))
		if sp < 0.01:
			sp = 0.0
		var sc := sp * float(pp.get("scrub", 0.0))
		_soap = maxf(_soap, sp)
		_scrub = maxf(_scrub, sc)
		_rinse = maxf(_rinse, sc * float(pp.get("rinse", 0.0)))
	else:
		_scrub = maxf(_scrub, float(ws["in_pass"]))
	var in_pass := clampf((_soap + _scrub + _rinse) / 3.0, 0.0, 0.999)  # never reaches the next tick by itself
	var wash := (float(done) + in_pass) / float(total)
	var drying := stage == &"secar"
	if drying:  # drying progress: how much of the soak seen when drying began is gone
		var soak: float = rug.call("dry_fraction_left") if rug.has_method("dry_fraction_left") \
			else float(rug.get("_soak")) / maxf(float(rug.get("_n_inside")), 1.0)
		if _soak0 <= 0.0:
			_soak0 = maxf(soak, 0.0001)
		var dn := _soak0 - Rug.DONE_SOAK  # 100% at the soak where the rug counts as dry
		_dry = maxf(_dry, 1.0 if dn <= 0.0001 else clampf((_soak0 - soak) / dn, 0.0, 1.0))
	elif stage != &"limpo":
		_soak0 = 0.0
		_dry = 0.0
	else:
		_dry = 1.0
	# monotonic inside a pass (a new pass only moves it forward too, from its tick)
	_frac = maxf(_frac, 1.0 if (stage == &"limpo" or drying) else wash)
	_drying = drying
	_ticks = total - 1
	var label := "Limpo!" if stage == &"limpo" else ("Secar" if drying else "Lavar")
	if label != _label:
		if label == "Limpo!":
			_pop()
		_label = label
	_state.text = "%s  %d%%" % [label, roundi((_dry if drying else _frac) * 100.0)]
	_bar.queue_redraw()


func reset_view() -> void:
	_frac = 0.0
	_pass_idx = -1
	_dry = 0.0
	_soak0 = 0.0


func _draw_bar() -> void:
	var w := _bar.size.x
	_bar.draw_rect(Rect2(0, 1, w, 10), HudStyle.TRACK)
	_bar.draw_rect(Rect2(0, 1, w * (_dry if _drying else _frac), 10), HudStyle.WATER)
	if _drying:
		return  # the drying bar is whole: no ticks
	for i in _ticks:  # a subtle notch between wash passes, inside the bar only
		var x := w * float(i + 1) / float(_ticks + 1)
		_bar.draw_rect(Rect2(x - 1.0, 1, 2, 10), Color(HudStyle.INK, 0.22))


## "Limpo!": a little pop (anticipation squash, overshoot, settle).
func _pop() -> void:
	_state.pivot_offset = Vector2(_state.size.x, _state.size.y * 0.5)
	var tw := create_tween()
	tw.tween_property(_state, "scale", Vector2(0.85, 0.85), 0.07)
	tw.tween_property(_state, "scale", Vector2(1.3, 1.3), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_state, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
