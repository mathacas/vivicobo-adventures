class_name Contratos
extends MenuScreen
## Contratos: the list of cleaning contracts (left) and the selected one's card (right): who hires you, the email-style
## paragraph, the modifiers, the required and bonus tasks with a padlock + reason on the ones whose tool you lack
## ("sem Cera: não chega a 100%"), the pay and the time limit. Newly unlocked contracts wear a NOVO chip.
## Data: ContractCatalog.generate(seed, {size, owned_tools}) (scripts/contracts). Accept = plain press (not irreversible).
## The card has a FIXED size (title, tag chips, message box, a scroll box of tasks, pay + button); the task list scrolls with the
## right stick (or wheel / PageUp-PageDown). Focus: list (up/down picks) -> right enters the tags (each shows its hint as a balloon)
## -> the button; X on a contract jumps to "Aceitar contrato", X again accepts.
## Molds: card, contract_row, task_row, chip, price_tag, locked_note, menu_button.

signal accepted(contract: Dictionary)
signal closed

const LIST_W := 520.0
const CARD_W := 780.0
const CARD_H := 760.0
const COUNT := 6
const MAIL_H := 176.0   ## the message box: fixed height, the text clips
const SCROLL_SPEED := 900.0  ## px/s at full right-stick deflection
const TOOL_NAMES := {&"aspirador": "Aspirador", &"agua": "Água", &"desengordurante": "Sabão", &"cera": "Cera", &"thinner": "Thinner",
	&"cortador": "Cortador", &"secador": "Secador"}
const ICON_DIR := "res://assets/ui/icons/%s.svg"
enum Focus { LIST, TAGS, ACCEPT }

var contracts: Array[Dictionary] = []
var new_seeds := {}  ## seeds that show NOVO (set by the host before it is added to the tree)
var sel := 0
var focus := Focus.LIST
var tag_sel := 0
var eco: Node

var _list_card: PanelContainer
var _detail_card: PanelContainer
var _list_col: VBoxContainer
var _detail_col: VBoxContainer
var _scroll: ScrollContainer  ## the task list: right stick / wheel / PageUp-PageDown
var _balloon: PanelContainer
var _tag_nodes: Array[Control] = []
var _scroll_keep := 0
var _owned: Array = []


func _enter_tree() -> void:
	eco = get_node("/root/Economy")


## The tools the player has today: the built-in ones, plus the bought ones (Economy owns "tool:<id>").
func owned_tools() -> Array:
	var out: Array = [&"aspirador", &"agua", &"desengordurante", &"cera", &"cortador", &"secador"]
	if eco.owns(&"tool:thinner"):
		out.append(&"thinner")
	return out


func build() -> void:
	_owned = owned_tools()
	if contracts.is_empty():
		for i in COUNT:
			contracts.append(ContractCatalog.generate(1000 * int(eco.slot) + i * 7 + 1, {"size": ["P", "P", "M", "M", "G", "G"][i], "owned_tools": _owned}))
		var back: Dictionary = eco.returning_offer(1000 * int(eco.slot) + 500, _owned)  # a past client calls again (Economy client book)
		if not back.is_empty():
			contracts[1] = back
	if new_seeds.is_empty() and eco.done_pct() == 0:
		new_seeds[contracts[0].seed] = true  # a fresh game: the first one is the new one
	var veil := ColorRect.new()
	veil.color = Color(HudStyle.NIGHT, 0.88)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var row := HudStyle.stack(false, 24)
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(row)
	_list_card = DSMolds.card(LIST_W, CARD_H)
	_detail_card = DSMolds.card(CARD_W, CARD_H)
	row.add_child(_list_card)
	row.add_child(_detail_card)
	for c: Control in [_list_card, _detail_card]:
		c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	_list_col = HudStyle.stack(true, 4)
	_list_card.add_child(_list_col)
	_detail_col = HudStyle.stack(true, 8)
	_detail_card.add_child(_detail_col)
	CoinCounter.shared()  # the ONE wallet (persistent, on its own top layer): never a copy per menu
	_render()
	MenuScreen.rise(_list_card)
	MenuScreen.rise(_detail_card, 0.08)


func current() -> Dictionary:
	return contracts[sel]


## Names of the tools the contract asks for that the player lacks.
func missing(c: Dictionary) -> Array:
	var out: Array = []
	for t: Dictionary in c.tasks:
		if t.locked and not t.tool in out:
			out.append(t.tool)
	return out


func _render() -> void:
	if _scroll and is_instance_valid(_scroll):
		_scroll_keep = _scroll.scroll_vertical
	if _balloon:
		_balloon.queue_free()
		_balloon = null
	_tag_nodes.clear()
	for col: Control in [_list_col, _detail_col]:
		for ch in col.get_children():
			col.remove_child(ch)
			ch.queue_free()
	_list_col.add_child(HudStyle.title("Contratos", 38, HudStyle.PURPLE))
	for i in contracts.size():
		var r := DSMolds.contract_row(contracts[i], i == sel, new_seeds.has(contracts[i].seed))
		r.mouse_filter = Control.MOUSE_FILTER_STOP
		r.gui_input.connect(_row_input.bind(i))
		r.mouse_entered.connect(_hover.bind(i))
		_list_col.add_child(r)
	_detail()


func _detail() -> void:
	var c := current()
	var col := _detail_col
	var t := HudStyle.title(str(c.title), 38, HudStyle.PURPLE)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(t)
	# tag chips (Cliente novo / de volta, the twists): focusable, each with a hint balloon
	var tags: Array = c.get("tags", [])
	var strip := HudStyle.stack(false, 8)
	strip.custom_minimum_size.y = 46  # room for the focus ring around the pills
	if tags.is_empty():  # older data: the modifier labels
		for m: String in c.modifier_labels:
			strip.add_child(DSMolds.chip(m, HudStyle.PEACH, HudStyle.INK))
	for i in tags.size():
		var tg: Dictionary = tags[i]
		var on := focus == Focus.TAGS and i == tag_sel  # the focused tag gets an offset outline, never a purple fill
		var chip := DSMolds.tag_chip(i, str(tg.label))
		if on:
			DSMolds.focus_ring(chip)
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.mouse_entered.connect(_tag_hover.bind(i))
		strip.add_child(chip)
		_tag_nodes.append(chip)
	col.add_child(strip)  # NOVO lives only on the list rows; the card has the "Cliente novo" tag
	# the message: who writes + the email, a fixed-height box
	var mail := HudStyle.panel(HudStyle.box(HudStyle.LAVENDER, 18, 16, 10))
	mail.custom_minimum_size = Vector2(0, MAIL_H)
	mail.clip_contents = true
	var mc := HudStyle.stack(true, 4)
	mail.add_child(mc)
	var who := HudStyle.body("%s · %s" % [c.client, c.household_label], 19, HudStyle.PURPLE_DEEP, 700)
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mc.add_child(who)
	var em := HudStyle.body(str(c.email), 19, HudStyle.INK, 500)
	em.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	em.max_lines_visible = 5
	em.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	em.custom_minimum_size = Vector2(CARD_W - 100.0, 0.0)
	mc.add_child(em)
	col.add_child(mail)
	# tools you lack
	var lack := missing(c)
	if not lack.is_empty():
		var names := PackedStringArray()
		for t_id: StringName in lack:
			names.append(TOOL_NAMES.get(t_id, str(t_id)))
		col.add_child(DSMolds.locked_note("Faltam: %s" % ", ".join(names), HudStyle.PEACH.darkened(0.35), 20))
	col.add_child(HudStyle.body("TAREFAS", 16, HudStyle.INK_SOFT, 700))
	# the task list: a scroll box of fixed height (it takes what is left of the card)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.custom_minimum_size.y = 120
	_scroll.add_child(DSMolds.contract_tasks(c))  # the shared task list (same rows as the pause card)
	col.add_child(_scroll)
	_more_hint = HudStyle.body("", 16, HudStyle.PURPLE, 700)
	_more_hint.custom_minimum_size.y = 20
	col.add_child(_more_hint)
	var foot := HudStyle.stack(false, 12)
	foot.add_child(DSMolds.price_tag(int(c.base_pay), true, false))
	if int(c.time_limit) > 0:
		var tm := HudStyle.stack(false, 6)
		tm.add_child(DSMolds.icon("clock", 24, HudStyle.PURPLE))
		tm.add_child(HudStyle.body("%d min" % maxi(int(c.time_limit) / 60, 1), 20, HudStyle.INK, 700))
		foot.add_child(tm)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var ok := DSMolds.primary_button("Aceitar contrato", focus == Focus.ACCEPT)
	ok.mouse_filter = Control.MOUSE_FILTER_STOP
	ok.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_accept_contract())
	foot.add_child(ok)
	col.add_child(foot)
	_restore_scroll.call_deferred()
	_show_balloon.call_deferred()


var _more_hint: Label


func _restore_scroll() -> void:
	if _scroll == null or not is_instance_valid(_scroll):
		return
	_scroll.scroll_vertical = _scroll_keep
	_update_more()


## "role para ver mais" while the task list has more below the fold.
func _update_more() -> void:
	if _more_hint == null or not is_instance_valid(_more_hint) or _scroll == null:
		return
	var bar := _scroll.get_v_scroll_bar()
	var over := bar.max_value - bar.page > 1.0
	var at_end := _scroll.scroll_vertical >= int(bar.max_value - bar.page) - 1
	_more_hint.text = "" if not over else ("mais tarefas abaixo (analógico direito)" if not at_end else "")


## Scrolls the task list by px (the right stick, the wheel, PageUp / PageDown and the tests use this).
func scroll_by(px: float) -> void:
	if _scroll and is_instance_valid(_scroll):
		_scroll.scroll_vertical = clampi(_scroll.scroll_vertical + int(px), 0, int(maxf(_scroll.get_v_scroll_bar().max_value - _scroll.get_v_scroll_bar().page, 0.0)))
		_update_more()


func scroll_max() -> float:
	if _scroll == null or not is_instance_valid(_scroll):
		return 0.0
	var bar := _scroll.get_v_scroll_bar()
	return maxf(bar.max_value - bar.page, 0.0)


func _process(delta: float) -> void:
	super(delta)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var ay := Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_Y)
		if absf(ay) > 0.25:
			scroll_by(ay * SCROLL_SPEED * delta)
	if Input.is_key_pressed(KEY_PAGEDOWN):
		scroll_by(SCROLL_SPEED * delta)
	elif Input.is_key_pressed(KEY_PAGEUP):
		scroll_by(-SCROLL_SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _detail_card and _detail_card.get_global_rect().has_point(event.position):
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_by(90.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_by(-90.0)


## The hint of the focused tag as a balloon under it.
func _show_balloon() -> void:
	if focus != Focus.TAGS or tag_sel >= _tag_nodes.size():
		return
	var tags: Array = current().get("tags", [])
	if tag_sel >= tags.size():
		return
	var hint := str(tags[tag_sel].get("hint", ""))
	if str(tags[tag_sel].get("label", "")).begins_with("Cliente novo"):
		hint = "Primeira vez que chama o Vivicobô"
	if hint == "":
		return
	var tn: Control = _tag_nodes[tag_sel]
	if not is_instance_valid(tn):
		return
	_balloon = HudStyle.panel(HudStyle.box(HudStyle.NIGHT, 14, 14, 8))
	var l := HudStyle.body(hint, 18, HudStyle.PAPER, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	_balloon.add_child(l)
	add_child(_balloon)
	_balloon.reset_size()
	var r := tn.get_global_rect()
	# beside the tag (it keeps the message header readable); under it when there is no room on the right
	var vw := get_viewport_rect().size.x
	if r.end.x + 16.0 + _balloon.size.x < vw - 16.0:
		_balloon.global_position = Vector2(r.end.x + 16.0, r.position.y - 6.0)
	else:
		_balloon.global_position = Vector2(clampf(r.position.x, 16.0, vw - _balloon.size.x - 16.0), r.end.y + 8.0)
	_balloon.pivot_offset = Vector2(0, 18)
	_balloon.scale = Vector2(0.8, 0.8)
	_balloon.modulate.a = 0.0
	var tw := _balloon.create_tween()
	tw.tween_property(_balloon, ^"modulate:a", 1.0, 0.1)
	tw.parallel().tween_property(_balloon, ^"scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tag_hover(i: int) -> void:
	if focus == Focus.TAGS and tag_sel == i:
		return
	focus = Focus.TAGS
	tag_sel = i
	_render()


func _hover(i: int) -> void:
	if i != sel:
		sel = i
		focus = Focus.LIST
		_scroll_keep = 0
		UiSfx.play(&"nav")
		_render()


func _row_input(e: InputEvent, i: int) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		sel = i
		focus = Focus.LIST
		_render()


func _nav(d: int) -> void:
	match focus:
		Focus.LIST:
			sel = wrapi(sel + d, 0, contracts.size())
			tag_sel = 0
			_scroll_keep = 0
		Focus.TAGS:
			if d > 0:
				focus = Focus.ACCEPT
			else:
				focus = Focus.LIST
		Focus.ACCEPT:
			focus = Focus.TAGS if d < 0 and not current().get("tags", []).is_empty() else (Focus.LIST if d < 0 else Focus.ACCEPT)
	UiSfx.play(&"nav")
	_render()


## Right: into the card (the tags, then the button); left: back to the list / the previous tag.
func _side(d: int) -> void:
	var tags: Array = current().get("tags", [])
	match focus:
		Focus.LIST:
			if d > 0:
				focus = Focus.TAGS if not tags.is_empty() else Focus.ACCEPT
		Focus.TAGS:
			var n := tag_sel + d
			if n < 0:
				focus = Focus.LIST
			elif n >= tags.size():
				focus = Focus.ACCEPT
			else:
				tag_sel = n
		Focus.ACCEPT:
			if d < 0:
				focus = Focus.TAGS if not tags.is_empty() else Focus.LIST
				tag_sel = maxi(tags.size() - 1, 0)
	UiSfx.play(&"nav")
	_render()


## X on a contract jumps the cursor to "Aceitar contrato"; X again accepts.
func _accept() -> void:
	if focus != Focus.ACCEPT:
		focus = Focus.ACCEPT
		UiSfx.play(&"tab")
		_render()
		return
	_accept_contract()


func _accept_contract() -> void:
	UiSfx.play(&"confirm")
	new_seeds.erase(current().seed)
	accepted.emit(current())


func _cancel() -> void:
	UiSfx.play(&"back")
	if focus != Focus.LIST:  # back from the card first returns to the list
		focus = Focus.LIST
		_render()
		return
	closed.emit()
