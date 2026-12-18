class_name TerminalMenu
extends PauseMenu
## The hub's terminal (HubLevel, station &"terminal"): contracts / stage select. For now a plain list of the
## levels (Levels.LIST, the hub itself left out); picking one loads it. Same mold and feel as the pause
## menu (paper card, list rows, device-aware hint bar); opened by the station, never by Esc / Start
## (Esc / Start / back close it).

const TERMINAL_REASON := &"terminal_menu"


func _title_text() -> String:
	return "Contratos"


func _reason() -> StringName:
	return TERMINAL_REASON


func _opens_on_pause() -> bool:
	return false


func _fill_rows(col: Control) -> void:
	col.add_child(_caption("FASES"))
	for lv: Dictionary in Levels.LIST:
		if lv.scene != Levels.HUB:
			_add_row(col, lv.name, _go.bind(lv.scene))
	col.add_child(_caption(""))
	_add_row(col, "Voltar", close)
