class_name Resultado
extends MenuScreen
## The results screen of "Finalizar contrato": the work line by line with its pay (bonuses and ônus included), the total
## counting up, 1-5 stars popping in one by one, and then it WAITS for the player's confirm (never moves on by itself).
## Confirm during the animation skips to the end; confirm at the end emits `continued` (the host goes back to Contratos with
## the new contracts highlighted). The wallet is the host's business: this screen only shows ContractCatalog.payout.
## Molds: card, result_row, price_tag, token_icon, menu_button. Sounds: coin_tick per line, count_tick on the count, star(i), tada.

signal continued(result: Dictionary)

const CARD_W := 700.0
const CARD_H := 820.0
const STAR_ICON := "res://assets/ui/icons/estrela4.svg"

var contract: Dictionary
var run := {"clean": 1.0, "extras_done": [], "time_left": -1.0, "penalties": 0}  ## what the player did (the host sets it)
var rooms: Array = []  ## [{name, done}]: why the pay is what it is (rooms done / not done)
var result: Dictionary
var speed := 1.0  ## tests raise it
var finished := false
var shown_total := 0

var card: PanelContainer
var _col: VBoxContainer
var _lines: Array[Control] = []
var _total_label: Label
var _stars: Array[Control] = []
var _button: Control
var _seq: Tween
var _scroll: ScrollContainer
var _kinds: Array[String] = []
var _amounts: Array[int] = []
var _run := 0  ## the running total while the lines tick in
var _rooms_flow: Control


func build() -> void:
	if contract.is_empty():
		contract = ContractCatalog.generate(1, {"size": "M"})
	# run.measure (CleanRewards.result().measure: rooms with their kinds + heavy work) when the host has it, else the plain fraction
	# the host passes CleanRewards.result() whole (debt cut, lost-and-found, vases); recompute only without it (tests, previews)
	var given: Dictionary = run.get("result", {})
	if given.has("rows"):
		result = given
	else:
		result = ContractCatalog.payout(contract, run.get("measure", float(run.clean)), run.extras_done, float(run.time_left), int(run.penalties))
	card = make_card(CARD_W, CARD_H, 0.9)
	_col = HudStyle.stack(true, 6)
	card.add_child(_col)
	var t := HudStyle.title("Contrato concluído", 44, HudStyle.PURPLE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.clip_text = true
	_col.add_child(t)
	var who := HudStyle.body("%s · %s" % [contract.title, contract.client], 21, HudStyle.INK_SOFT, 600)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_col.add_child(who)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	_col.add_child(gap)
	# the ledger: base, "Não limpou: …" (minus), "Bônus: …" (bonus); the Total row is the big one below. A fixed-height scroll
	# box: the list follows the newest row while it ticks in.
	_col.add_theme_constant_override(&"separation", 8)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var rows_col := HudStyle.stack(true, 8)
	rows_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(rows_col)
	_col.add_child(_scroll)
	for rw: Dictionary in result.rows:
		if rw.kind == "total":
			continue
		var r := DSMolds.result_row(str(rw.label), int(rw.amount), str(rw.kind), str(rw.get("note", "")))
		r.modulate.a = 0.0
		rows_col.add_child(r)
		_lines.append(r)
		_kinds.append(str(rw.kind))
		_amounts.append(int(rw.amount))
	if false:  # the rooms are ledger lines now (check / half / cross), not chips  # rooms done (check) / not done (cross): the reason for the percentage
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override(&"h_separation", 8)
		flow.add_theme_constant_override(&"v_separation", 6)
		for r: Dictionary in rooms:
			var ok: bool = r.done
			var chip := HudStyle.panel(HudStyle.box(HudStyle.MINT_SOFT if ok else Color(HudStyle.PEACH, 0.35), 999, 12, 3))
			var hb := HudStyle.stack(false, 6)
			chip.add_child(hb)
			var tint: Color = HudStyle.INK if ok else HudStyle.PEACH.darkened(0.5)
			hb.add_child(DSMolds.check(20, tint) if ok else DSMolds.cross(20, tint))
			hb.add_child(HudStyle.body(str(r.name), 18, HudStyle.INK, 700))
			flow.add_child(chip)
		flow.custom_minimum_size.x = CARD_W - 80.0
		_col.add_child(flow)
		_rooms_flow = flow
	var tot := HudStyle.stack(false, 10)
	var tl := HudStyle.title("Total", 36, HudStyle.INK)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tot.add_child(tl)
	var cell := DSMolds.amount_cell(0, 44, HudStyle.PURPLE_DEEP, false)  # same column as the rows above
	_total_label = cell.get_node("Value")
	tot.add_child(cell)
	var pad := Control.new()
	pad.custom_minimum_size.x = 8  # the same inner margin as the rows: the coins line up in one column
	tot.add_child(pad)
	_col.add_child(tot)
	var stars := HudStyle.stack(false, 8)
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 5:
		var s := DSMolds.icon(STAR_ICON, 64, HudStyle.TRACK)
		s.pivot_offset = Vector2(32, 32)
		stars.add_child(s)
		_stars.append(s)
	_col.add_child(stars)
	_button = DSMolds.menu_button("Continuar", true)
	_button.modulate.a = 0.0
	_col.add_child(_button)
	MenuScreen.rise(card)
	_play.call_deferred()


func _play() -> void:
	var d := 1.0 / speed
	_seq = create_tween()
	_seq.tween_interval(0.55 * d)  # the card settles first
	for i in _lines.size():  # "pum, pum, pum": each row stamps in (big, then settles) with a tick; the pitch steps down on the losses
		var r := _lines[i]
		_seq.tween_callback(_tick_row.bind(i))
		r.scale = Vector2(1.18, 1.18)
		r.pivot_offset = Vector2(CARD_W * 0.3, RESULT_PIVOT)
		_seq.tween_property(r, ^"modulate:a", 1.0, 0.08 * d)
		_seq.parallel().tween_property(r, ^"scale", Vector2.ONE, 0.26 * d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_seq.parallel().tween_method(_count_to, 0.0, 1.0, 0.3 * d).set_delay(0.04)  # the total moves with each line (up on gains, down on losses)
		_seq.tween_interval(0.3 * d)
	_seq.tween_interval(0.2 * d)
	_seq.tween_callback(_bump_total)  # lands exactly on the payout (floored at 0)
	_seq.tween_interval(0.3 * d)
	for i in 5:
		if i < int(result.stars):
			_seq.tween_callback(_pop_star.bind(i))
			_seq.tween_interval(0.38 * d)
		else:
			_seq.tween_callback(func() -> void: pass)
	_seq.tween_interval(0.2 * d)
	_seq.tween_callback(_done)


const RESULT_PIVOT := 23.0


func _tick_row(i: int) -> void:
	var kind := _kinds[i] if i < _kinds.size() else "gain"
	UiSfx.play(&"coin_tick", 0.85 if kind == "loss" else (1.12 if kind == "bonus" else 1.0))
	_from_run = maxi(_run, 0)
	_run += _amounts[i] if i < _amounts.size() else 0
	_to_run = maxi(_run, 0)
	if _scroll and is_instance_valid(_scroll):
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
var _last_tick := -1


var _from_run := 0
var _to_run := 0

func _count_to(f: float) -> void:
	shown_total = roundi(lerpf(float(_from_run), float(_to_run), f))
	_total_label.text = str(shown_total)


func _set_total(f: float, total: int) -> void:
	shown_total = roundi(total * f)
	_total_label.text = str(shown_total)
	var tick := int(f * 12.0)
	if tick != _last_tick:
		_last_tick = tick
		UiSfx.count_tick(tick, 12)


func _bump_total() -> void:
	_set_total(1.0, int(result.total))
	_total_label.pivot_offset = _total_label.size * 0.5
	var t := _total_label.create_tween()
	t.tween_property(_total_label, ^"scale", Vector2(1.25, 1.25), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_total_label, ^"scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A star pops: anticipation dip, overshoot, settle, in the gold of the legendary rarity.
func _pop_star(i: int) -> void:
	var s := _stars[i]
	UiSfx.star(i)
	s.modulate = HudStyle.RARITY[&"lendario"]
	s.scale = Vector2(0.2, 0.2)
	var t := s.create_tween()
	t.tween_property(s, ^"scale", Vector2(0.85, 0.85), 0.05).set_trans(Tween.TRANS_SINE)
	t.tween_property(s, ^"scale", Vector2(1.45, 1.45), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(s, ^"scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	s.rotation = deg_to_rad(-25.0)
	t.parallel().tween_property(s, ^"rotation", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ShopFx.burst(card, s.get_global_rect().get_center() - card.get_global_rect().position, [HudStyle.RARITY[&"lendario"], HudStyle.PAPER], 8, 90.0)


func _done() -> void:
	finished = true
	UiSfx.play(&"tada")
	_button.modulate.a = 1.0
	_button.pivot_offset = _button.size * 0.5
	_button.scale = Vector2(0.8, 0.8)
	_button.create_tween().tween_property(_button, ^"scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Confirm: skips the animation while it plays, then (and only then) moves on.
func _accept() -> void:
	if not finished:
		if _seq:
			_seq.custom_step(120.0)
		return
	UiSfx.play(&"confirm")
	continued.emit(result)


func _cancel() -> void:
	_accept()
