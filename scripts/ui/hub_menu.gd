class_name HubMenu
extends MenuScreen
## The hub as a menu (for now): Contratos and Loja, over the night colour, with the Vivico Tokens wallet and the slot.
## The same Loja / Contratos screens open from the base station inside a level. Molds: card, menu_button, CoinCounter.

signal contract_accepted(contract: Dictionary)
signal back_requested

const CARD_W := 520.0

var sel := 0
var eco: Node
var change_scene := true
var rows: Array[PanelContainer] = []
var card: PanelContainer
var overlay: Control  ## the open Loja / Contratos, if any

var _col: VBoxContainer
const ITEMS := ["Contratos", "Loja", "Menu principal"]


func _enter_tree() -> void:
	eco = get_node("/root/Economy")


func build() -> void:
	var bg := ColorRect.new()
	bg.color = HudStyle.NIGHT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	card = DSMolds.card(CARD_W, 0.0)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(card)
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	_col = HudStyle.stack(true, 4)
	card.add_child(_col)
	CoinCounter.shared()  # the ONE wallet (persistent, on its own top layer): never a copy per menu
	_render()
	MenuScreen.rise(card)


func _render() -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	rows.clear()
	var t := HudStyle.title("Base", 72, HudStyle.PURPLE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(t)
	var s := HudStyle.body("Jogo %d" % eco.slot, 22, HudStyle.INK_SOFT, 600)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(s)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	_col.add_child(gap)
	for i in ITEMS.size():
		var b := DSMolds.menu_button(ITEMS[i], i == sel)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.gui_input.connect(_row_input.bind(i))
		b.mouse_entered.connect(_hover.bind(i))
		b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
		_col.add_child(b)
		rows.append(b)


func _hover(i: int) -> void:
	if overlay == null and i != sel:
		sel = i
		UiSfx.play(&"nav")
		_render()


func _row_input(e: InputEvent, i: int) -> void:
	if overlay == null and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		sel = i
		_accept()


func _nav(d: int) -> void:
	if overlay:
		return
	sel = wrapi(sel + d, 0, ITEMS.size())
	UiSfx.play(&"nav")
	_render()


func _accept() -> void:
	if overlay:
		return
	UiSfx.play(&"confirm")
	match sel:
		0:
			open_contratos()
		1:
			open_loja()
		_:
			back_requested.emit()
			if change_scene:
				get_tree().change_scene_to_file.call_deferred("res://scenes/main_menu.tscn")


func _cancel() -> void:
	if overlay == null:
		UiSfx.play(&"back")
		back_requested.emit()
		if change_scene:
			get_tree().change_scene_to_file.call_deferred("res://scenes/main_menu.tscn")


func open_contratos() -> void:
	var c: Contratos = load("res://scenes/ui/contratos.tscn").instantiate()
	c.accepted.connect(func(k: Dictionary) -> void:
		var scene := ContractFlow.accept(k)  # stores Economy.active_contract, hands it to the level loaders
		contract_accepted.emit(k)
		if change_scene:
			ContractFlow.go(scene))
	c.closed.connect(_close_overlay)
	_open(c)


func open_loja() -> void:
	var l: Loja = load("res://scenes/ui/loja.tscn").instantiate()
	l.closed.connect(_close_overlay)
	_open(l)


func _open(n: Control) -> void:
	overlay = n
	add_child(n)
	hints.visible = false


func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null
	hints.visible = true
