@tool
extends PanelContainer
## Status header shared by the GPC docks (Git, Tasks): flat, edge to edge, FIXED height.
## Icon + headline (+ meta on the right) + up to 2 detail lines, and a 2 px state line at the
## bottom that sweeps in yellow while a job runs. Text that doesn't fit is cut with "…" and the
## whole text goes in the tooltip, so the header never grows and the buttons below never jump.
## Look: gpc_style.gd.

const S = preload("res://addons/gpc_master_tool/gpc_style.gd")
const IconeEstado: GDScript = preload("res://addons/gpc_master_tool/gpc_status_icon.gd")
const BarraTrabalho: GDScript = preload("res://addons/gpc_master_tool/gpc_sweep_bar.gd")

## Fixed height of the header (without the state line).
const HEIGHT: int = 66
const LINE: int = 2

var icone: Control
var _manchete: Label
var _meta: Label
var _detalhe: Label
var _linha: Control


func _init() -> void:
	add_theme_stylebox_override("panel", S.flat(Color(0, 0, 0, 0), 0, 0))
	custom_minimum_size = Vector2(0, HEIGHT + LINE)
	clip_contents = true
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 0)
	add_child(coluna)
	var fundo: PanelContainer = PanelContainer.new()
	fundo.add_theme_stylebox_override("panel", S.flat(S.raised_color(), S.PAD, 5))
	fundo.custom_minimum_size = Vector2(0, HEIGHT)
	fundo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(fundo)
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	fundo.add_child(linha)
	icone = IconeEstado.new()
	icone.custom_minimum_size = Vector2(22, 22)
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(icone)
	var textos: VBoxContainer = VBoxContainer.new()
	textos.add_theme_constant_override("separation", 1)
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_child(textos)
	var topo: HBoxContainer = HBoxContainer.new()
	topo.add_theme_constant_override("separation", 8)
	textos.add_child(topo)
	_manchete = S.label("", 13)
	_manchete.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	S.shrink(_manchete)
	topo.add_child(_manchete)
	_meta = S.label("", 11, S.TEXT_DIM)
	_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	topo.add_child(_meta)
	_detalhe = S.label("", 11, S.TEXT_DIM)
	_detalhe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalhe.max_lines_visible = 2
	_detalhe.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	textos.add_child(_detalhe)
	_linha = BarraTrabalho.new()
	_linha.custom_minimum_size = Vector2(0, LINE)
	coluna.add_child(_linha)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Shows a state. `modo` = gpc_status_icon Modo; `cor` = the state line color;
## `busy` = the line sweeps (a job is running). `tip` is added to the tooltip.
func show_state(modo: int, cor: Color, headline: String, detail: String, meta: String = "",
		busy: bool = false, tip: String = "") -> void:
	icone.modo = modo
	_manchete.text = headline
	_detalhe.text = detail
	_meta.text = meta
	_linha.ativo = busy
	_linha.linha = cor
	var partes: PackedStringArray = [headline]
	if detail != "":
		partes.append(detail)
	if tip != "":
		partes.append(tip)
	tooltip_text = "\n".join(partes)


func headline() -> String:
	return _manchete.text


func detail() -> String:
	return _detalhe.text
