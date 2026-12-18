class_name DockMenu
extends PauseMenu
## The dock menu (every HouseLevel, group &"dock_menu"): parked on the dock (Robot.at_base), CUSTOMIZE
## (T / triangle-Y) opens it instead of going straight to the customizer. Rows: Customizar, Loja,
## Contratos, Finalizar contrato. The game screens hook in through the signals (the menu closes first,
## then emits); a signal nobody listens to falls back: Contratos = the levels list (TerminalMenu),
## Loja / Finalizar = "Em breve!".
## Same mold and feel as the pause menu (paper card, list rows, device-aware hint bar).

signal shop_requested             ## "Loja"
signal contracts_requested        ## "Contratos": pick a contract / stage
signal contract_finish_requested  ## "Finalizar contrato": end this level's contract, open the results screen

const DOCK_REASON := &"dock_menu"

var robot: Robot
var _contracts_fallback: TerminalMenu


func _init() -> void:
	name = "DockMenu"
	add_to_group(&"dock_menu")


func _title_text() -> String:
	return "Base"


func _reason() -> StringName:
	return DOCK_REASON


func _opens_on_pause() -> bool:
	return false


func _fill_rows(col: Control) -> void:
	_add_row(col, "Customizar", _pick.bind(_customize))
	_add_row(col, "Loja", _pick.bind(_emit_or_soon.bind(shop_requested)))
	_add_row(col, "Contratos", _pick.bind(_contracts))
	_add_row(col, "Finalizar contrato", _pick.bind(_emit_or_soon.bind(contract_finish_requested)))
	col.add_child(_caption(""))
	_add_row(col, "Voltar", close)


## Opens before the customizer sees the press (this node is later in the tree, so its _input runs first).
func _input(event: InputEvent) -> void:
	if not _open and event.is_action_pressed(GameInput.CUSTOMIZE) and _can_open():
		open()
		get_viewport().set_input_as_handled()  # neither the customizer nor a scan
		return
	super(event)


func _can_open() -> bool:
	return robot != null and robot.at_base() and not TimeFlow.is_held() and not robot.wheel_open and not robot.is_hopping()


## Close the card first, then act once the game time runs again.
func _pick(action: Callable) -> void:
	close()
	action.call_deferred()


func _customize() -> void:
	var hud: CleanHud = get_parent().get(&"hud") if get_parent() else null
	if hud == null:
		return
	for n: Node in hud.get_children():
		if n is RobotCustomizer:
			(n as RobotCustomizer).open()


func _contracts() -> void:
	if not contracts_requested.get_connections().is_empty():
		contracts_requested.emit()
		return
	if _contracts_fallback == null:
		_contracts_fallback = TerminalMenu.new()
		get_parent().add_child(_contracts_fallback)
	_contracts_fallback.open()


func _emit_or_soon(sig: Signal) -> void:
	if sig.get_connections().is_empty():
		RobotSpeech.say("Em breve!")
	sig.emit()
