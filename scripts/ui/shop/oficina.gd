class_name Oficina
extends Control
## The Oficina shop (hub bench): tools, tank upgrades and plus versions at a fixed price, paid in Vivico Tokens.
## Standalone UI scene (scenes/ui/oficina.tscn); the hub station instances it and frees it on `closed`.
## Data comes from eco.SHOP (price_of, level_of, buy); this screen only lists and confirms.
## Molds: DSMolds.card, tab_pill, shop_row, menu_button, CoinCounter (wallet), HintBar. Feel: the card rises
## stretched and settles, the selected row swells, buying squashes the row and bursts sparkles, the wallet
## counts down by itself (CoinCounter).

signal closed
signal bought(id: StringName)

const CARD_W := 720.0
const CARD_H := 650.0
const ROWS := 5  ## rows in the window: 6 would grow the card past CARD_H on the Melhorias tab
const REPEAT_FIRST := 0.38
const REPEAT_EVERY := 0.12

const TABS := [
	{"name": "Ferramentas", "ids": [&"tool_thinner"]},
	{"name": "Tanques", "ids": [&"tank_agua", &"tank_desengordurante", &"tank_cera", &"tank_thinner"]},
	{"name": "Melhorias", "ids": [&"agua_plus", &"sabao_plus", &"cera_plus", &"cortador_plus", &"thinner_plus", &"secador_turbo", &"politriz", &"lanterna_plus", &"bateria_plus"]},
]
const ICONS := {&"tool_thinner": "thinner", &"tank_agua": "agua", &"tank_desengordurante": "desengordurante", &"tank_cera": "cera",
	&"tank_thinner": "thinner", &"agua_plus": "agua", &"sabao_plus": "desengordurante", &"cera_plus": "cera", &"cortador_plus": "cortador",
	&"thinner_plus": "thinner", &"secador_turbo": "secador", &"politriz": "pano",
	&"lanterna_plus": "res://assets/skins/hd/icons/lightbulb.svg", &"bateria_plus": "res://assets/skins/hd/icons/lightbulb.svg"}
const DETAIL := {
	&"tool_thinner": "Dissolve tinta seca e raspa com a espátula",
	&"agua_plus": "A mancha comum sai em 1 passada do pano molhado",
	&"sabao_plus": "Gasta 40% menos, óleo sai em 1 passada, antialérgico",
	&"cera_plus": "Gasta 40% menos cera",
	&"cortador_plus": "Corte mais limpo, +10% de alcance",
	&"thinner_plus": "Dissolve a tinta seca em 1 passada",
	&"secador_turbo": "Esquenta com o uso e seca em volta e à frente",
	&"politriz": "Polimento mais limpo, +10% de alcance",
	&"lanterna_plus": "Mais forte, ilumina longe, sem piscar",
	&"bateria_plus": "Dura 120 s em vez de 45 s",
}
const NEEDS_NAMES := {&"tool:thinner": "Precisa do Thinner"}

var tab := 0
var sel := 0
var confirming := false  ## the "Comprar?" step of the selected entry
var confirm_sel := 0
var card: PanelContainer
var embedded := false  ## inside the Loja: Q / E belong to its page tabs, the inner tabs use left / right only
var hold: DSMolds.HoldButton  ## "Comprar": hold accept (irreversible)
var eco: Node  ## the Economy autoload (by path: scripts compile without the autoload being registered)

var _col: VBoxContainer
var _hints: PauseMenu.MenuHints
var _msg: Label
var _anim: Tween
var _repeat_t := 0.0
var _rows_nodes: Array[Control] = []
var _head: Label


func _enter_tree() -> void:
	eco = get_node("/root/Economy")


func _ready() -> void:
	GameInput.ensure()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(HudStyle.NIGHT, 0.7)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	card = DSMolds.card(CARD_W, CARD_H)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.size = Vector2(CARD_W, CARD_H)
	card.offset_left = -CARD_W * 0.5
	card.offset_right = CARD_W * 0.5
	card.offset_top = -CARD_H * 0.5
	card.offset_bottom = CARD_H * 0.5
	add_child(card)
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	_col = HudStyle.stack(true, 6)
	card.add_child(_col)
	CoinCounter.shared()  # the ONE wallet (persistent, on its own top layer)
	_hints = PauseMenu.MenuHints.new()
	_hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.offset_bottom = -HudStyle.SAFE
	add_child(_hints)
	if not Input.get_connected_joypads().is_empty():
		_hints.use_pad(Input.get_connected_joypads()[0])
	_render()
	_rise()


# ------------------------------------------------------------------ data
func ids() -> Array:
	return TABS[tab].ids


## The shop row of `id` for the current wallet: {icon, name, detail, state, price, note}.
func entry(id: StringName) -> Dictionary:
	var e: Dictionary = eco.SHOP[id]
	var lv: int = eco.level_of(id)
	var prices: Array = e.prices
	var price: int = eco.price_of(id)
	var detail: String = DETAIL.get(id, "")
	if e.has("tank"):
		var base: float = Robot.TANK_BASE.get(e.tank, 500.0) + eco.TANK_STEP * lv
		var unit := "g" if e.tank == &"cera" else "ml"
		detail = "%d → %d %s" % [base, base + eco.TANK_STEP, unit] if lv < prices.size() else "%d %s (máximo)" % [base, unit]
	if prices.size() > 1:
		detail = "Nível %d/%d · %s" % [lv, prices.size(), detail] if detail != "" else "Nível %d/%d" % [lv, prices.size()]
	var state := "buy"
	var note := ""
	if e.has("grants") and eco.owns(e.grants):
		state = "owned"
	elif lv >= prices.size():
		state = "max"
	elif price < 0:
		state = "locked"
		note = NEEDS_NAMES.get(e.get("needs", &""), "Bloqueado")
	elif eco.coins < price:
		state = "poor"
	var ic: String = ICONS.get(id, "agua")
	return {"icon": ic if ic.begins_with("res://") else "res://assets/ui/icons/%s.svg" % ic, "name": e.name, "detail": detail, "state": state, "price": price, "note": note}


func current_id() -> StringName:
	return ids()[sel]


# ------------------------------------------------------------------ render
func _render(pop := true) -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	_rows_nodes.clear()
	var head := HudStyle.stack(false, 10)
	_col.add_child(head)
	_head = HudStyle.title("Oficina", 40, HudStyle.PURPLE)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_head)
	if confirming:
		_render_confirm()
		return
	var tabs := HudStyle.stack(false, 8)
	for i in TABS.size():
		tabs.add_child(DSMolds.tab_pill(TABS[i].name, i == tab))
	_col.add_child(tabs)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	_col.add_child(gap)
	var list := ids()
	var first := clampi(sel - ROWS + 1, 0, maxi(list.size() - ROWS, 0))  # a window that follows the selection
	for i in range(first, mini(first + ROWS, list.size())):
		var o: Dictionary = entry(list[i])
		o["selected"] = i == sel
		var row := DSMolds.shop_row(o)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.gui_input.connect(_row_input.bind(i))
		row.mouse_entered.connect(_hover.bind(i))
		row.resized.connect(func() -> void: row.pivot_offset = row.size * 0.5)
		_col.add_child(row)
		_rows_nodes.append(row)
		if i == sel and pop:
			row.scale = Vector2(0.96, 0.96)
			row.create_tween().tween_property(row, ^"scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.add_child(fill)
	_msg = HudStyle.body("", 21, HudStyle.INK_SOFT, 600)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(_msg)


func _render_confirm() -> void:
	var id := current_id()
	var o := entry(id)
	var big := DSMolds.icon(o.icon, 96, HudStyle.PAPER)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var top := Control.new()
	top.custom_minimum_size.y = 12
	_col.add_child(top)
	_col.add_child(big)
	var nm := HudStyle.title(o.name, 34, HudStyle.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	_col.add_child(nm)
	var dt := HudStyle.body(o.detail, 21, HudStyle.INK_SOFT, 600)
	dt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dt.clip_text = true
	_col.add_child(dt)
	var pt := DSMolds.price_tag(o.price, true, false)
	pt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_col.add_child(pt)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.add_child(fill)
	hold = null
	for i in 2:
		var b: PanelContainer
		if i == 0:
			hold = DSMolds.HoldButton.new("Comprar", confirm_sel == 0)
			hold.confirmed.connect(buy_current)
			b = hold
		else:
			b = DSMolds.menu_button("Voltar", i == confirm_sel)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.gui_input.connect(_confirm_input.bind(i))
		b.mouse_entered.connect(func() -> void:
			if confirm_sel != i:
				confirm_sel = i
				_render(false))
		b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
		_col.add_child(b)
		_rows_nodes.append(b)


## Opening: the card rises stretched, overshoots squashed and settles.
func _rise() -> void:
	if _anim:
		_anim.kill()
	card.modulate.a = 0.0
	card.scale = Vector2(0.8, 0.8)
	_anim = create_tween()
	_anim.tween_property(card, ^"modulate:a", 1.0, 0.18)
	_anim.parallel().tween_property(card, ^"scale", Vector2(0.97, 1.05), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim.tween_property(card, ^"scale", Vector2(1.03, 0.98), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_anim.tween_property(card, ^"scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ actions
func set_tab(i: int) -> void:
	tab = wrapi(i, 0, TABS.size())
	sel = 0
	confirming = false
	_render()


func move(d: int) -> void:
	UiSfx.play(&"nav")
	if confirming:
		confirm_sel = wrapi(confirm_sel + d, 0, 2)
	else:
		sel = wrapi(sel + d, 0, ids().size())
	_render()


## Accept: on the list it opens the confirmation (or says why it cannot); on the confirmation it buys or goes back.
func press() -> void:
	if confirming:
		if confirm_sel == 1:
			UiSfx.play(&"back")
			confirming = false
			_render()
		return  # "Comprar" is a hold button: it buys by itself
	var o := entry(current_id())
	match o.state:
		"buy":
			UiSfx.play(&"confirm")
			confirming = true
			confirm_sel = 0
			_render()
		"poor":
			_say("Faltam %d Vivico Tokens" % (o.price - eco.coins))
			UiSfx.play(&"locked")
			_shake()
		"locked":
			_say(o.note)
			UiSfx.play(&"locked")
			_shake()
		_:
			_say("Você já tem tudo isso")


## Buys the selected entry and celebrates. Returns whether it was bought.
func buy_current() -> bool:
	var id := current_id()
	var ok: bool = eco.buy(id)
	confirming = false
	_render(false)
	if ok:
		UiSfx.play(&"purchase")
		bought.emit(id)
		var at := card.size * 0.5
		ShopFx.burst(card, at, [HudStyle.PURPLE, HudStyle.PEACH, HudStyle.MINT, HudStyle.WATER], 22, 260.0)
		ShopFx.toast(card, "Comprado!", at + Vector2(0.0, -150.0), HudStyle.PURPLE)
		var t := card.create_tween()  # the card squashes like a stamp
		t.tween_property(card, ^"scale", Vector2(1.04, 0.96), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(card, ^"scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return ok


func back() -> void:
	UiSfx.play(&"back")
	if confirming:
		confirming = false
		_render()
	else:
		closed.emit()


func _say(text: String) -> void:
	if _msg:
		_msg.text = text


func _shake() -> void:
	if _rows_nodes.is_empty():
		return
	var i := clampi(sel - clampi(sel - ROWS + 1, 0, maxi(ids().size() - ROWS, 0)), 0, _rows_nodes.size() - 1)
	var r := _rows_nodes[i]
	var t := r.create_tween()
	for d in [8.0, -7.0, 5.0, -3.0, 0.0]:
		t.tween_property(r, ^"position:x", r.position.x + d, 0.045).set_trans(Tween.TRANS_SINE)


func _hover(i: int) -> void:
	if i != sel and not confirming:
		sel = i
		_render()


func _row_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		sel = i
		press()


func _confirm_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		confirm_sel = i
		press()


func _process(delta: float) -> void:
	var dir := int(Input.is_action_pressed(GameInput.MENU_DOWN)) - int(Input.is_action_pressed(GameInput.MENU_UP))
	if Input.is_action_just_pressed(GameInput.MENU_UP) or Input.is_action_just_pressed(GameInput.MENU_DOWN):
		if dir != 0:
			move(dir)
		_repeat_t = REPEAT_FIRST
	elif dir != 0:
		_repeat_t -= delta
		if _repeat_t <= 0.0:
			move(dir)
			_repeat_t = REPEAT_EVERY
	if not confirming:
		var nxt := Input.is_action_just_pressed(GameInput.MENU_RIGHT) or (not embedded and Input.is_action_just_pressed(GameInput.TAB_NEXT))
		var prv := Input.is_action_just_pressed(GameInput.MENU_LEFT) or (not embedded and Input.is_action_just_pressed(GameInput.TAB_PREV))
		if nxt:
			UiSfx.play(&"tab")
			set_tab(tab + 1)
		elif prv:
			UiSfx.play(&"tab")
			set_tab(tab - 1)
	if Input.is_action_just_pressed(GameInput.MENU_ACCEPT):
		press()
	elif Input.is_action_just_pressed(GameInput.MENU_BACK) or Input.is_action_just_pressed(GameInput.PAUSE):
		back()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_hints.use_pad(event.device)
	elif event is InputEventKey or event is InputEventMouseButton:
		_hints.use_keys()
