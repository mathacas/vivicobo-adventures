class_name FinishConfirm
extends MenuScreen
## "Finalizar contrato": the last check before the results (irreversible: the contract ends and is paid, so the button is a HOLD).
## Under 100% it says what is left ("Ainda falta limpar: sala, quarto. Entregar mesmo assim?") and the default focus is
## "Voltar a limpar"; at 100% the focus starts on "Entregar". Back leaves without finishing.
## Molds: card, summary_row, locked_note, HoldButton, menu_button.

signal confirmed
signal closed

const CARD_W := 640.0
const CARD_H := 520.0

var contract: Dictionary
var clean := 0.0
var missing_rooms: Array = []  ## names of the rooms still dirty
var sel := -1  ## 0 = Entregar (hold), 1 = Voltar a limpar; -1 = the default for the state
var hold: DSMolds.HoldButton
var card: PanelContainer
var _col: VBoxContainer


func build() -> void:
	if sel < 0:
		sel = 1 if clean < 0.995 else 0
	card = make_card(CARD_W, CARD_H, 0.8)
	_col = HudStyle.stack(true, 8)
	card.add_child(_col)
	_render()
	MenuScreen.rise(card)


func _render() -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	var t := HudStyle.title("Finalizar contrato?", 42, HudStyle.PURPLE)
	t.clip_text = true
	_col.add_child(t)
	var who := HudStyle.body("%s · %s" % [contract.get("title", ""), contract.get("client", "")], 22, HudStyle.INK_SOFT, 600)
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_col.add_child(who)
	_col.add_child(DSMolds.summary_row("Limpo", clean))
	if clean < 0.995:
		var names := ", ".join(PackedStringArray(missing_rooms.map(func(n: Variant) -> String: return str(n).to_lower())))
		var msg := "Ainda falta limpar: %s" % names if names != "" else "Ainda tem sujeira pela casa"
		var m := HudStyle.body(msg, 21, HudStyle.PEACH.darkened(0.45), 700)
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.max_lines_visible = 3
		m.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		m.custom_minimum_size = Vector2(CARD_W - 80.0, 0.0)
		_col.add_child(m)
		_col.add_child(HudStyle.body("Entregar mesmo assim? O pagamento é proporcional ao que foi feito.", 19, HudStyle.INK_SOFT, 600))
	else:
		_col.add_child(HudStyle.body("Tudo limpo! Pode entregar o serviço.", 21, HudStyle.INK_SOFT, 600))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.add_child(fill)
	hold = DSMolds.HoldButton.new("Entregar", sel == 0)
	hold.confirmed.connect(func() -> void: confirmed.emit())
	_col.add_child(hold)
	var back := DSMolds.menu_button("Voltar a limpar" if clean < 0.995 else "Voltar", sel == 1)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	back.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_cancel())
	_col.add_child(back)


func _nav(_d: int) -> void:
	sel = 1 - sel
	UiSfx.play(&"nav")
	_render()


func _accept() -> void:
	if sel == 1:
		_cancel()


func _cancel() -> void:
	UiSfx.play(&"back")
	closed.emit()
