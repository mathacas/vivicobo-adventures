extends Control
## The Design System showcase: every mold of DSMolds in every state, on the HUD backdrop.
## Official (and only) UI showcase scene; ui_check measures it. Add a mold = add it here.

@export var page := 1  ## 1: lists / params / swatches / summary (design_system.tscn); 2: results, focus, buttons (design_system_2.tscn)

const W := 1920.0
const H := 1080.0
const CARD_W := 400.0
const CARD_H := 640.0


func _ready() -> void:
	name = "DesignSystem"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = HudStyle.NIGHT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var row := HudStyle.stack(false, 36)
	row.position = Vector2(HudStyle.SAFE * 2.0, HudStyle.SAFE * 2.0)
	add_child(row)
	if page == 2:
		row.add_child(_ledger())
		row.add_child(_focus_and_buttons())
	else:
		row.add_child(_lists())
		row.add_child(_params())
		row.add_child(_swatches())
		row.add_child(_summary())
	var hints := HintBar.new()  # the hint bar mold, live
	hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hints.offset_bottom = -HudStyle.SAFE
	hints.add_to_group(DSMolds.GROUP)
	add_child(hints)
	var gauge := DSMolds.hold_gauge()
	gauge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	gauge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	gauge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	gauge.offset_bottom = -HudStyle.SAFE - 96.0
	add_child(gauge)
	gauge.show_progress("Limpando o visual…", 0.6)
	CoinCounter.shared()  # the wallet mold (the one shared instance)


func _card(title: String) -> Array:
	var card := DSMolds.card(CARD_W, CARD_H)
	var col := HudStyle.stack(true, 6)
	card.add_child(col)
	var head := HudStyle.title(title, 26, HudStyle.INK)
	col.add_child(head)
	return [card, col]


## Tab strip + list rows: selected, worn, worn with a suffix, special badge, colour dot, long text.
func _lists() -> Control:
	var c := _card("Lista")
	var col: BoxContainer = c[1]
	var tabs := HudStyle.stack(false, 8)
	for i in 3:
		tabs.add_child(DSMolds.tab_pill(["Cor", "Estampa", "Antena"][i], i == 1))
	col.add_child(tabs)
	col.add_child(DSMolds.list_row("Nenhum", {"worn": true, "pop": false}))
	col.add_child(DSMolds.list_row("Selecionado", {"selected": true, "pop": false}))
	col.add_child(DSMolds.list_row("Com selo especial", {"badge": true, "pop": false}))
	col.add_child(DSMolds.list_row("Em uso com posição", {"worn": true, "suffix": "Centro", "pop": false}))
	col.add_child(DSMolds.list_row("Com amostra de cor", {"swatch": HudStyle.PEACH, "pop": false}))
	col.add_child(DSMolds.list_row("Um nome muito muito comprido que nunca pode alargar o cartão inteiro", {"pop": false}))
	return c[0]


## Result ledger rows: gain / partial / loss with the note sub-line, a bonus, a debt-style negative.
func _ledger() -> Control:
	var c := _card("Resultado")
	var col: BoxContainer = c[1]
	col.add_child(DSMolds.result_row("Cozinha · completa", 120, "gain"))
	col.add_child(DSMolds.result_row("Sala · 60%", 34, "partial", "faltou: manchas"))
	col.add_child(DSMolds.result_row("Banheiro · não limpou", -30, "loss", "faltou: manchas, óleo"))
	col.add_child(DSMolds.result_row("Bônus: sujeira pesada", 40))
	return c[0]


## Focus ring on a tag (concentric), the filled primary button (idle / focused), the robot glyph and the partial mark.
func _focus_and_buttons() -> Control:
	var c := _card("Foco e botões")
	var col: BoxContainer = c[1]
	var tags := HudStyle.stack(false, 20)
	var tag := DSMolds.chip("Cliente novo", HudStyle.MINT, HudStyle.INK)
	tags.add_child(tag)
	tags.add_child(DSMolds.chip("Sem foco", HudStyle.PEACH, HudStyle.INK))
	col.add_child(tags)
	DSMolds.focus_ring(tag)
	col.add_child(DSMolds.primary_button("Aceitar contrato", false, 330.0))
	col.add_child(DSMolds.primary_button("Aceitar contrato", true, 330.0))
	var g := HudStyle.stack(false, 16)
	g.add_child(DSMolds.RobotGlyph.new(48.0, HudStyle.PURPLE, HudStyle.PAPER))
	g.add_child(DSMolds.HalfGlyph.new(32.0, HudStyle.PURPLE))
	col.add_child(g)
	var bats := HudStyle.stack(true, 8)  # the flashlight battery badge: full, low (coral + pulse), empty
	for v in [0.9, 0.15, 0.0]:
		var bb := BatteryBadge.new()
		bb.showcase = true
		bb.lit = true
		bb.value = v
		bats.add_child(bb)
	col.add_child(bats)
	return c[0]


## Parameter rows: one value column, the selected one with arrows.
func _params() -> Control:
	var c := _card("Ajustar · Bola 2")
	var col: BoxContainer = c[1]
	var names := ["Posição X", "Posição Y", "Posição Z", "Giro", "Escala", "Largura", "Altura", "Profundidade"]
	var vals := ["+0.0 cm", "-3.5 cm", "+12.0 cm", "-8°", "1.00×", "1.30×", "0.80×", "1.00×"]
	for i in names.size():
		col.add_child(DSMolds.param_row(names[i], vals[i], i == 3))
	return c[0]


## Summary rows: one line per room (the base overview): name, thin bar, % (a check when done).
func _summary() -> Control:
	var c := _card("Casa")
	var col: BoxContainer = c[1]
	var names := ["Sala", "Cozinha", "Corredor", "Quarto", "Banheiro"]
	var fr := [0.42, 0.0, 0.97, 1.0, 0.65]
	for i in names.size():
		col.add_child(DSMolds.summary_row(names[i], fr[i]))
	return c[0]


## Swatch grid: the cursor ring, the worn check, and a "same as" first cell.
func _swatches() -> Control:
	var c := _card("Cor 2")
	var col: BoxContainer = c[1]
	var cols: Array = [Color("#9b5cf0"), Color("#c9b3ff"), Color("#ff7fb0"), Color("#ef3b47"), Color("#ff9230"),
		Color("#ffd23a"), Color("#6ee7b7"), Color("#4caf50"), Color("#3b8cff"), Color("#26337f"), Color("#f2ece0"), Color("#8c8f99")]
	col.add_child(DSMolds.value_row("Cor 1", "Roxo", Color("#9b5cf0"), true))
	col.add_child(DSMolds.value_row("Cor 2", "Igual à Cor 1", Color("#9b5cf0"), false))
	col.add_child(DSMolds.swatch_grid(cols, 6, 3, 5, Color("#9b5cf0")))
	var cap := HudStyle.body("Menta", 22, HudStyle.INK_SOFT, 700)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(cap)
	return c[0]
