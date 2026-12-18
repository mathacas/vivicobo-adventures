class_name StationUi
extends Node
## The base station's screens inside a level (HouseLevel adds one): the DockMenu rows Loja / Contratos / Finalizar contrato open
## the same screens as the hub menu, over the paused level (TimeFlow reason `station_ui`), so buying a missing product mid-level works.
##   Contratos: accepting stores Economy.active_contract and loads the level the contract names (ContractFlow).
##   Finalizar contrato: HOLD to confirm -> Resultado (ContractCatalog.payout from the level's clean %) -> confirm -> the total is
##   paid once, the contract cleared, and the game goes back to the hub menu.

signal went_to(scene: String)  ## a scene change was requested (tests listen instead of changing)

const REASON := &"station_ui"

var level: Node
var change_scene := true
var layer: CanvasLayer  ## the open screen's layer, if any


static func attach(lvl: Node) -> StationUi:
	var s := StationUi.new()
	s.name = "StationUi"
	s.level = lvl
	lvl.add_child(s)
	return s


func _ready() -> void:
	var dock := get_tree().get_first_node_in_group(&"dock_menu") as DockMenu
	if dock == null:
		return
	dock.shop_requested.connect(open_loja)
	dock.contracts_requested.connect(open_contratos)
	dock.contract_finish_requested.connect(open_finish)


func _eco() -> Node:
	return get_node("/root/Economy")


func _show(screen: Control) -> void:
	close()
	layer = CanvasLayer.new()
	layer.layer = 58
	layer.process_mode = Node.PROCESS_MODE_ALWAYS  # the level is paused under it, the screen is not
	layer.add_child(screen)
	add_child(layer)
	TimeFlow.hold(REASON)


func close() -> void:
	if layer:
		layer.queue_free()
		layer = null
	TimeFlow.release(REASON)


func open_loja() -> void:
	var l: Loja = load("res://scenes/ui/loja.tscn").instantiate()
	l.closed.connect(close)
	_show(l)


func open_contratos() -> void:
	var c: Contratos = load("res://scenes/ui/contratos.tscn").instantiate()
	c.closed.connect(close)
	c.accepted.connect(func(k: Dictionary) -> void:
		var scene := ContractFlow.accept(k)
		close()
		_go(scene))
	_show(c)


func _rewards() -> CleanRewards:
	return get_tree().get_first_node_in_group(CleanRewards.GROUP) as CleanRewards


## Every room of the level: {name, done} (all its floors finished).
func rooms_state() -> Array:
	var by := {}
	var order: Array = []
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if p.grass:
			continue
		if not by.has(p.display_name):
			by[p.display_name] = true
			order.append(p.display_name)
		by[p.display_name] = by[p.display_name] and (p.done or p.clean_fraction() >= 0.995)
	return order.map(func(n: String) -> Dictionary: return {"name": n, "done": by[n]})


func open_finish() -> void:
	var active: Dictionary = _eco().active_contract
	var rw := _rewards()
	if active.is_empty() or rw == null:
		RobotSpeech.say("Nenhum contrato ativo")
		return
	var f := FinishConfirm.new()
	f.contract = active
	f.clean = rw.clean_fraction()
	for r: Dictionary in rooms_state():
		if not r.done:
			f.missing_rooms.append(r.name)
	f.closed.connect(close)
	f.confirmed.connect(_show_results)
	_show(f)


func _show_results() -> void:
	var rw := _rewards()
	var r: Resultado = load("res://scenes/ui/resultado.tscn").instantiate()
	r.contract = _eco().active_contract
	r.rooms = rooms_state()
	var rr := rw.result([], -1.0)  # CleanRewards.result: lines, total, stars, tally, penalty_notes, clean (does not pay)
	r.run = {"measure": rr.get("measure", rr.clean), "clean": rr.clean, "extras_done": [], "time_left": -1.0, "penalties": (rr.penalty_notes as Array).size(), "result": rr}
	var key := rw.level_key
	r.continued.connect(func(res: Dictionary) -> void:
		ContractFlow.settle(res, key)
		close()
		_go(Levels.HUB_MENU))
	_show(r)


func _go(scene: String) -> void:
	went_to.emit(scene)
	if change_scene:
		ContractFlow.go(scene)  # fade to black, change, hold, ease out
