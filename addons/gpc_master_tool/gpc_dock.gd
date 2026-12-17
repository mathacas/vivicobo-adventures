@tool
extends PanelContainer
## Painel "GPC Git": Check, Pull e Send no Git, com um clique.
## O git roda numa thread separada para o editor não travar.
## Layout (top to bottom): status header with a fixed height (gpc_status_header.gd), Check + Pull,
## the list of files changed by you (double-click opens), Send (task, message, Check, Send),
## an in-dock alert (GPC Check problems, smoke failures), Send configs, the QA strip (smoke / QA
## runners of the project, gpc_qa.gd) and the log.
## Send = GPC Check -> smoke (skipped when the last smoke passed after your last change) -> commit,
## pull and push. A failure stops before the commit and shows the alert (Copy log / Send anyway).
## Textos da interface em inglês; o visual vem do gpc_style.gd (igual em todas as ferramentas).

## Avisa quando um trabalho que mexe nos arquivos terminou (o GPC Tasks recarrega).
signal repo_changed

const S = preload("res://addons/gpc_master_tool/gpc_style.gd")
const G = preload("res://addons/gpc_master_tool/gpc_git.gd")
const Q = preload("res://addons/gpc_master_tool/gpc_qa.gd")
const Store = preload("res://addons/gpc_master_tool/gpc_tasks_store.gd")
const Check = preload("res://addons/gpc_master_tool/gpc_check.gd")
const Cabecalho: GDScript = preload("res://addons/gpc_master_tool/gpc_status_header.gd")
const Modo = preload("res://addons/gpc_master_tool/gpc_status_icon.gd").Modo

## De quanto em quanto tempo o painel confere sozinho se tem novidade no GitHub.
const MINUTOS_CHECAGEM: float = 5.0
## Depois de quantos segundos trabalhando o painel avisa que está demorando.
const SEGUNDOS_DEMORA: float = 40.0
## While the panel is visible, how often it recounts the local changes (no internet: git status only).
const SEGUNDOS_LOCAL: float = 10.0
## Name of the "Send configs" job (shown on the header).
const ACAO_CONFIGS: String = "Sending configs…"
const ACAO_ENVIO: String = "Sending…"
const DICA_CONFIGS: String = "Sends only the configs saved in the debug tools (HUD layout, presets, defaults). Nothing else goes."
const DICA_COM_ENVIO: String = "Also send the saved configs every time you press Send (in their own commit, before yours).\nOff: Send leaves them out and they go only with Send configs."
## Per-user, per-project setting (editor project metadata) of the "With Send" checkbox.
const META_SECAO: String = "gpc_git"
const META_CONFIGS: String = "configs_with_send"
## How many commits the History tab shows.
const HISTORICO: int = 30
const DICA_SEND: String = "Runs GPC Check and the smoke first (the smoke is skipped if it already passed after your last change). Sends only if they pass."

var _cab: Control  ## gpc_status_header.gd
var _btn_check: Button
var _btn_pull: Button
var _btn_push: Button
var _btn_configs: Button
var _chk_configs: CheckBox
var _btn_help: Button
var _task_pick: OptionButton
var _task_done: CheckBox
var _msg_edit: LineEdit
var _log: RichTextLabel
var _contagem: Label
var _arquivos: Tree
var _menu: PopupMenu
var _assinatura: String = ""
var _abas: TabBar
var _historico: Tree
var _assinatura_hist: String = ""
var _alerta: PanelContainer
var _alerta_titulo: Label
var _alerta_texto: Label
var _alerta_enviar: Button
var _alerta_acao: Callable
var _qa_ui: Dictionary = {}  ## kind -> {dot, text, button}

var _thread: Thread
var _repo: String
var _ocupado: bool = false  ## trabalho que o usuário pediu (trava os botões)
var _conferindo: bool = false  ## checagem automática (não trava nada)
var _acao: String = ""
var _tempo: float = 0.0
var _fila: Callable  ## clique feito durante a checagem automática: roda quando ela acabar
var _info: Dictionary = {}
var _resultado: Dictionary = {}  ## último "terminou" (fica na tela até a próxima ação)
var _deu_conflito: bool = false
var _btn_check_regras: Button

## QA runner (smoke / QA) in its own thread; "" = none running.
var _qa_thread: Thread
var _qa_tipo: String = ""
var _qa_pid: int = 0
var _qa_tempo: float = 0.0
var _qa_enviar: bool = false  ## Send is waiting for this smoke
var _qa_cancelado: bool = false


func _ready() -> void:
	_repo = ProjectSettings.globalize_path("res://")
	# Sem isso o git pode ficar esperando senha num terminal invisível e travar.
	OS.set_environment("GIT_TERMINAL_PROMPT", "0")
	# Lê o nome uma vez agora, antes de qualquer thread (os dois painéis usam o mesmo).
	G.user_name(_repo)
	_montar()
	_mostrar_estado()
	var timer: Timer = Timer.new()
	timer.wait_time = MINUTOS_CHECAGEM * 60.0
	timer.timeout.connect(_conferir.bind(true))
	add_child(timer)
	timer.start()
	# Light local recount (saved configs, changed files): the 5-minute check needs the internet.
	var local: Timer = Timer.new()
	local.wait_time = SEGUNDOS_LOCAL
	local.timeout.connect(_on_local_timer)
	add_child(local)
	local.start()
	_conferir(true)


func _notification(what: int) -> void:
	# Back from the game window or another app: the human may have saved configs meanwhile.
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_atualizar_local()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and is_visible_in_tree():
		_atualizar_local()


func _on_local_timer() -> void:
	if is_visible_in_tree():
		_atualizar_local()


## Recounts the local numbers (git status, configs to send) in the thread, without fetch.
## Skipped while any git job runs: that job refreshes the numbers when it ends.
func _atualizar_local() -> void:
	if _ocupado or _conferindo or not is_inside_tree() or _repo.is_empty():
		return
	if _thread and _thread.is_started() and _thread.is_alive():
		return
	_rodar(_job_info)


func _exit_tree() -> void:
	if _qa_tipo != "":
		Q.stop(_qa_pid)
	if _qa_thread and _qa_thread.is_started():
		_qa_thread.wait_to_finish()
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


var _jogo_rodando: bool = false
func _process(delta: float) -> void:
	# The game just stopped: the configs it saved show up now, not at the next check.
	var rodando: bool = Engine.is_editor_hint() and EditorInterface.is_playing_scene()
	if _jogo_rodando and not rodando:
		_atualizar_local()
	_jogo_rodando = rodando
	if _ocupado:
		_tempo += delta
	if _qa_tipo != "":
		_qa_tempo += delta
	if _ocupado or _qa_tipo != "":
		_mostrar_estado()
	if _ocupado or _conferindo:
		_conferir_thread_morta(delta)


## Se a thread acabou e o "terminou" não chegou (ela quebrou no meio, ex.: o Godot
## recarregou o script), o painel não fica preso em "Pulling…" para sempre.
var _sem_resposta: float = 0.0
func _conferir_thread_morta(delta: float) -> void:
	if _thread == null or not _thread.is_started() or _thread.is_alive():
		_sem_resposta = 0.0
		return
	_sem_resposta += delta
	if _sem_resposta < 2.0:
		return  # o "terminou" normal chega no próximo quadro
	_sem_resposta = 0.0
	if _conferindo:
		_concluir(true, {})  # era a checagem automática: um clique na fila roda agora
	else:
		_concluir(false, _erro("Interrupted", "The job stopped in the middle. Press Check to see where things are."))


# ======================================================================
# Interface
# ======================================================================

func _montar() -> void:
	S.setup_panel(self, 0)
	var raiz: VBoxContainer = VBoxContainer.new()
	raiz.add_theme_constant_override("separation", 0)
	add_child(raiz)

	# Status header: fixed height, edge to edge.
	_cab = Cabecalho.new()
	raiz.add_child(_cab)

	var margem: MarginContainer = MarginContainer.new()
	for lado: String in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, S.PAD if lado != "top" else 10)
	margem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raiz.add_child(margem)
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	margem.add_child(coluna)

	# Receive: Check + Pull on one row.
	var receber: HBoxContainer = HBoxContainer.new()
	receber.add_theme_constant_override("separation", 8)
	coluna.add_child(receber)
	_btn_check = S.button("Check", _conferir.bind(false))
	_btn_check.tooltip_text = "Checks GitHub for updates (only looks: your files are not touched)."
	_btn_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	S.shrink(_btn_check)
	receber.add_child(_btn_check)
	_btn_pull = S.button("Pull", _on_pull_pressed, true)
	_btn_pull.tooltip_text = "Gets what the team sent. Your changes are kept."
	_btn_pull.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_pull.size_flags_stretch_ratio = 2.0
	S.shrink(_btn_pull)
	receber.add_child(_btn_pull)

	# Changes | History: the files changed by you, or the last commits with ↓ / ↑.
	var cab_mudancas: HBoxContainer = HBoxContainer.new()
	cab_mudancas.add_theme_constant_override("separation", 6)
	coluna.add_child(_espaco(4))
	coluna.add_child(cab_mudancas)
	_abas = TabBar.new()
	_abas.add_tab("Changes")
	_abas.add_tab("History")
	_abas.set_tab_tooltip(0, "Files changed by you (not sent yet).")
	_abas.set_tab_tooltip(1, "Last %d commits. ↓ arrived, Pull to get it · ↑ yours, not sent yet." % HISTORICO)
	_abas.add_theme_font_size_override("font_size", 11)
	_abas.clip_tabs = false  # both tabs always whole (no scroll arrows)
	_abas.tab_changed.connect(_on_aba)
	cab_mudancas.add_child(_abas)
	_contagem = S.label("", 10, S.PRIMARY)
	_contagem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contagem.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cab_mudancas.add_child(_contagem)
	_arquivos = _lista([52, 0, 22])
	_arquivos.tooltip_text = "Double-click opens the file. Right-click for more."
	_arquivos.item_activated.connect(_on_arquivo_ativado)
	_arquivos.item_mouse_selected.connect(_on_arquivo_clique)
	coluna.add_child(_arquivos)
	_historico = _lista([22, 0, 96])
	_historico.visible = false
	_historico.tooltip_text = "Double-click a commit to see its files in the log."
	_historico.item_activated.connect(_on_commit_ativado)
	coluna.add_child(_historico)
	_menu = PopupMenu.new()
	_menu.add_item("Open", 0)
	_menu.add_item("Show in FileSystem", 1)
	_menu.add_item("Copy path", 2)
	_menu.id_pressed.connect(_on_menu)
	add_child(_menu)

	# Send
	coluna.add_child(_espaco(4))
	coluna.add_child(S.section("Send"))
	var linha_task: HBoxContainer = HBoxContainer.new()
	linha_task.add_theme_constant_override("separation", 8)
	coluna.add_child(linha_task)
	_task_pick = S.option_button(["No task"])
	_task_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_task_pick.tooltip_text = "Which task is this? The task moves to In progress (or Done) by itself."
	_task_pick.button_down.connect(_preencher_tasks)
	S.shrink(_task_pick)
	linha_task.add_child(_task_pick)
	_task_done = CheckBox.new()
	_task_done.text = "Finished"
	_task_done.tooltip_text = "Marks the task as Done when you send."
	linha_task.add_child(_task_done)

	var linha_msg: HBoxContainer = HBoxContainer.new()
	linha_msg.add_theme_constant_override("separation", 8)
	coluna.add_child(linha_msg)
	_msg_edit = S.line_edit("What did you do? (optional)")
	_msg_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_msg_edit.text_submitted.connect(func(_t: String) -> void: _on_push_pressed())
	linha_msg.add_child(_msg_edit)
	var auto: Button = S.button("Auto", _auto_mensagem)
	auto.tooltip_text = "Fills the message from the files you changed (free, no AI)."
	linha_msg.add_child(auto)

	var linha_envio: HBoxContainer = HBoxContainer.new()
	linha_envio.add_theme_constant_override("separation", 8)
	coluna.add_child(linha_envio)
	_btn_check_regras = S.button("Check", _on_check_regras_pressed)
	_btn_check_regras.tooltip_text = "GPC Check: looks for problems in your changes (project rules, Godot 3 syntax, conflict markers…). Also runs before Send."
	S.shrink(_btn_check_regras)
	_btn_check_regras.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_envio.add_child(_btn_check_regras)
	_btn_push = S.button("Send my changes", _on_push_pressed)
	_btn_push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_push.size_flags_stretch_ratio = 2.0
	S.shrink(_btn_push)
	linha_envio.add_child(_btn_push)

	_montar_alerta(coluna)

	# Só aparece quando dá conflito.
	_btn_help = S.button("Ask Dolabô to fix it", _on_help_pressed)
	S.paint_button(_btn_help, Color(S.PRIMARY, 0.12), S.PRIMARY, S.PRIMARY)
	_btn_help.tooltip_text = "Copies a ready-made request. Paste it in the Claude chat."
	_btn_help.visible = false
	coluna.add_child(_btn_help)

	# Configs saved by the human in the debug tools: one click, commits only them (the list of
	# paths lives in tools/git/config_paths.txt; this button runs tools/gpc/git/send_configs.sh).
	var linha_configs: HBoxContainer = HBoxContainer.new()
	linha_configs.add_theme_constant_override("separation", 8)
	coluna.add_child(linha_configs)
	_btn_configs = S.button("Send configs", _on_configs_pressed)
	_btn_configs.tooltip_text = DICA_CONFIGS
	_btn_configs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	S.shrink(_btn_configs)
	linha_configs.add_child(_btn_configs)
	_chk_configs = CheckBox.new()
	_chk_configs.text = "With Send"
	_chk_configs.tooltip_text = DICA_COM_ENVIO
	_chk_configs.button_pressed = _configs_com_envio()
	_chk_configs.toggled.connect(_on_configs_com_envio)
	linha_configs.add_child(_chk_configs)

	# QA strip: last smoke / QA and the buttons that run them.
	coluna.add_child(_espaco(4))
	var faixa: PanelContainer = PanelContainer.new()
	faixa.add_theme_stylebox_override("panel", S.flat(S.raised_color(), 10, 6))
	coluna.add_child(faixa)
	var linhas_qa: VBoxContainer = VBoxContainer.new()
	linhas_qa.add_theme_constant_override("separation", 4)
	faixa.add_child(linhas_qa)
	for tipo: String in ["smoke", "qa"]:
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		linhas_qa.add_child(h)
		var dot: Label = S.label("●", 11, S.TEXT_DIM)
		h.add_child(dot)
		var texto: Label = S.label("", 11, S.TEXT)
		texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texto.mouse_filter = Control.MOUSE_FILTER_PASS
		S.shrink(texto)
		h.add_child(texto)
		var btn: Button = S.small_button("▶ Run " + Q.KINDS[tipo].name, _on_qa_pressed.bind(tipo), Q.KINDS[tipo].tip)
		btn.custom_minimum_size = Vector2(84, 22)
		h.add_child(btn)
		_qa_ui[tipo] = {"dot": dot, "text": texto, "button": btn}

	# Log
	coluna.add_child(_espaco(4))
	coluna.add_child(S.section("Log"))
	var caixa_log: PanelContainer = S.sunken()
	caixa_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(caixa_log)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.custom_minimum_size = Vector2(0, 80)
	_log.add_theme_font_size_override("normal_font_size", 11)
	_log.add_theme_color_override("default_color", Color(1, 1, 1, 0.72))
	caixa_log.add_child(_log)
	_preencher_tasks()


## Flat sunken list with fixed-width columns (0 = the column that expands).
func _lista(larguras: Array) -> Tree:
	var t: Tree = Tree.new()
	t.columns = larguras.size()
	t.hide_root = true
	t.select_mode = Tree.SELECT_ROW
	t.allow_rmb_select = true
	t.custom_minimum_size = Vector2(0, 96)
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for c: int in larguras.size():
		if larguras[c] > 0:
			t.set_column_expand(c, false)
			t.set_column_custom_minimum_width(c, larguras[c])
	t.add_theme_stylebox_override("panel", S.flat(S.sunken_color(), 2, 4))
	t.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	t.add_theme_font_size_override("font_size", 12)
	t.add_theme_constant_override("v_separation", 2)
	t.add_theme_constant_override("draw_guides", 0)
	return t


func _on_aba(i: int) -> void:
	_arquivos.visible = i == 0
	_historico.visible = i == 1
	_mostrar_estado()


func _espaco(altura: int) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0, altura)
	return c


## In-dock alert (GPC Check problems, smoke failures): title, failure lines, Copy log, Send anyway, ✕.
func _montar_alerta(coluna: VBoxContainer) -> void:
	_alerta = PanelContainer.new()
	_alerta.visible = false
	coluna.add_child(_alerta)
	var dentro: VBoxContainer = VBoxContainer.new()
	dentro.add_theme_constant_override("separation", 6)
	_alerta.add_child(dentro)
	var topo: HBoxContainer = HBoxContainer.new()
	dentro.add_child(topo)
	_alerta_titulo = S.label("", 12, S.ERROR)
	_alerta_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_alerta_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	topo.add_child(_alerta_titulo)
	var fechar: Button = S.small_button("✕", _fechar_alerta, "Close")
	fechar.custom_minimum_size = Vector2(22, 20)
	topo.add_child(fechar)
	_alerta_texto = S.label("", 11, S.TEXT)
	_alerta_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alerta_texto.max_lines_visible = 6
	_alerta_texto.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	dentro.add_child(_alerta_texto)
	var botoes: HBoxContainer = HBoxContainer.new()
	botoes.add_theme_constant_override("separation", 8)
	dentro.add_child(botoes)
	var copiar: Button = S.button("Copy log", _copiar_log)
	copiar.tooltip_text = "Copies the whole log (Ctrl+V in the Claude chat to get it fixed)."
	copiar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botoes.add_child(copiar)
	_alerta_enviar = S.button("Send anyway", _on_alerta_enviar)
	_alerta_enviar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	S.paint_button(_alerta_enviar, Color(S.ERROR, 0.08), Color(S.ERROR, 0.45), S.ERROR)
	botoes.add_child(_alerta_enviar)


func _mostrar_alerta(cor: Color, titulo: String, linhas: PackedStringArray, enviar: Callable) -> void:
	_alerta.add_theme_stylebox_override("panel", S.box(Color(cor, 0.07), Color(cor, 0.55), 1, 4, -1, 8))
	_alerta_titulo.text = titulo
	_alerta_titulo.add_theme_color_override("font_color", cor)
	_alerta_texto.text = "\n".join(linhas)
	_alerta_texto.tooltip_text = _alerta_texto.text
	_alerta_texto.visible = not linhas.is_empty()
	_alerta_acao = enviar
	_alerta_enviar.visible = enviar.is_valid()
	_alerta.visible = true


func _fechar_alerta() -> void:
	_alerta.visible = false
	_alerta_acao = Callable()


func _on_alerta_enviar() -> void:
	var acao: Callable = _alerta_acao
	_fechar_alerta()
	if acao.is_valid():
		acao.call()


func _copiar_log() -> void:
	DisplayServer.clipboard_set(_log.get_parsed_text())
	_say("Log copied. Paste it (Ctrl+V) in the Claude chat.", "#ffe135")


## Atualiza o cabeçalho e os botões a partir do que está acontecendo agora.
func _mostrar_estado() -> void:
	var atras: int = _info.get("atras", 0)
	var frente: int = _info.get("frente", 0)
	var alterados: int = _visiveis(_info.get("arquivos", [])).size()
	var meta: String = str(_info.get("branch", "…"))
	if _info.has("hora"):
		meta += " · " + str(_info.hora)
	var qa_rodando: bool = _qa_tipo != ""
	var ocupado: bool = _ocupado or qa_rodando

	var modo: int = Modo.OK
	var cor: Color = S.OK
	var manchete: String = ""
	var detalhe: String = ""
	if qa_rodando:
		modo = Modo.GIRANDO
		cor = S.PRIMARY
		manchete = "Running %s… %ds" % [Q.KINDS[_qa_tipo].name.to_lower(), int(_qa_tempo)]
		detalhe = "Sends by itself if it passes." if _qa_enviar else "You can keep using Godot. Results go to the log."
	elif _ocupado:
		modo = Modo.GIRANDO
		cor = S.PRIMARY
		manchete = _acao
		if _tempo >= SEGUNDOS_DEMORA:
			detalhe = "Working for %ds. Taking a while: if a GitHub login window opened, it may be behind Godot." % int(_tempo)
		else:
			detalhe = "Working for %ds. You can keep using Godot." % int(_tempo)
	# Um "Done!" antigo dá lugar às novidades quando chega coisa nova.
	elif not _resultado.is_empty() and not (_resultado.modo == Modo.OK and atras > 0):
		modo = _resultado.modo
		manchete = _resultado.titulo
		detalhe = _resultado.detalhe
		cor = _resultado.cor
	elif _info.is_empty():
		modo = Modo.GIRANDO
		manchete = "Checking GitHub…"
		detalhe = "Just looking, your files are not touched."
		cor = Color(1, 1, 1, 0.2)
	elif atras > 0:
		modo = Modo.NOVIDADE
		manchete = "%d update(s) to pull" % atras
		detalhe = "Press Pull to get what the team sent."
		cor = S.PRIMARY
	else:
		manchete = "Up to date"
		detalhe = "You have everything from GitHub."

	# Second line: what is yours (all idle states).
	if not ocupado and not _info.is_empty():
		var seus: PackedStringArray = []
		if alterados > 0:
			seus.append("%d changed by you" % alterados)
		if frente > 0:
			seus.append("%d commit(s) not sent" % frente)
		if _conferindo:
			seus.append("checking GitHub…")
		if not seus.is_empty():
			detalhe += "\n" + " · ".join(seus)
	_cab.show_state(modo, cor, manchete, detalhe, meta, ocupado or _conferindo and _info.is_empty())

	_btn_pull.disabled = ocupado
	_btn_check.disabled = ocupado
	_btn_check_regras.disabled = ocupado
	_btn_pull.text = "Pull  (%d)" % atras if atras > 0 and not ocupado else "Pull"
	_msg_edit.editable = not ocupado
	_mostrar_send(qa_rodando)
	_mostrar_configs(ocupado)
	_mostrar_qa()
	_mostrar_arquivos()


## Send button: "■ Cancel" while its smoke runs; "⚠" when the last QA is bad or old.
func _mostrar_send(qa_rodando: bool) -> void:
	if qa_rodando and _qa_enviar:
		_btn_push.disabled = false
		_btn_push.text = "■ Cancel"
		_btn_push.tooltip_text = "Stops the smoke. Nothing is sent."
		S.paint_button(_btn_push, Color(1, 1, 1, 0.06), Color(0, 0, 0, 0), S.TEXT)
		return
	_btn_push.disabled = _ocupado or qa_rodando
	var avisos: PackedStringArray = _avisos_qa()
	if avisos.is_empty():
		_btn_push.text = "Send my changes"
		_btn_push.tooltip_text = DICA_SEND
		S.paint_button(_btn_push, Color(1, 1, 1, 0.06), Color(0, 0, 0, 0), S.TEXT)
	else:
		_btn_push.text = "⚠ Send my changes"
		_btn_push.tooltip_text = DICA_SEND + "\n\n" + "\n".join(avisos)
		S.paint_button(_btn_push, Color(S.WARN, 0.08), Color(S.WARN, 0.6), S.WARN)


## Warnings about the last full QA (new regressions or old). Empty = fine or no QA runner.
func _avisos_qa() -> PackedStringArray:
	var avisos: PackedStringArray = []
	var qa: Dictionary = _info.get("qa", {})
	if qa.is_empty() or not Q.has_runner(_repo, "qa"):
		return avisos
	if int(qa.get("new", -1)) > 0:
		avisos.append("⚠ The last QA had %d new regression(s)." % qa.new)
	if _qa_velho():
		avisos.append("⚠ The last QA is old (run QA before a milestone)." if qa.get("exists", false) else "⚠ QA never ran on this computer.")
	return avisos


func _qa_velho() -> bool:
	return Q.is_stale(_info.get("qa", {}), int(_info.get("qa_commits", 0)), Time.get_unix_time_from_system())


func _mostrar_configs(ocupado: bool) -> void:
	var configs: int = _info.get("configs", -1)
	_btn_configs.disabled = ocupado or configs == 0
	if _ocupado and _acao == ACAO_CONFIGS:
		_btn_configs.text = "Sending configs…"
	elif configs > 0:
		# A fresh count always wins over the text of the last send (that text used to stick).
		_btn_configs.text = configs_text(configs, _info.get("configs_hora", 0))
	elif _resultado.has("configs_texto"):
		_btn_configs.text = _resultado.configs_texto
	elif configs == 0:
		_btn_configs.text = "Send configs  (none changed)"
	else:
		_btn_configs.text = "Send configs"
	var lista: PackedStringArray = _info.get("configs_arquivos", PackedStringArray())
	_btn_configs.tooltip_text = DICA_CONFIGS
	if not lista.is_empty():
		_btn_configs.tooltip_text += "\n\nWill send:\n" + "\n".join(lista)
	_chk_configs.disabled = ocupado


## QA strip: "Smoke 18:04 · ok" with a colored dot; the running one shows "■ Stop".
func _mostrar_qa() -> void:
	for tipo: String in _qa_ui:
		var ui: Dictionary = _qa_ui[tipo]
		var nome: String = Q.KINDS[tipo].name
		var tem: bool = Q.has_runner(_repo, tipo)
		var info: Dictionary = _info.get(tipo, {})
		var velho: bool = tipo == "qa" and info.get("exists", false) and _qa_velho()
		var botao: Button = ui.button
		var cor: Color = S.TEXT_DIM
		var texto: String = ""
		if _qa_tipo == tipo:
			texto = "%s running… %ds" % [nome, int(_qa_tempo)]
			cor = S.PRIMARY
			botao.text = "■ Stop"
			botao.disabled = false
		else:
			botao.text = "▶ Run " + nome
			botao.disabled = not tem or _qa_tipo != "" or _ocupado
			if not tem:
				texto = "%s: no %s here" % [nome, Q.KINDS[tipo].script]
			elif info.get("exists", false):
				texto = "%s %s · %s" % [nome, info.get("when", "?"), Q.summary(info, velho)]
				var n: int = info.get("new", -1)
				cor = S.ERROR if n > 0 else (S.WARN if velho or n < 0 else S.OK)
			else:
				texto = "%s · %s" % [nome, Q.summary(info)]
		(ui.text as Label).text = texto
		(ui.text as Label).tooltip_text = str(info.get("text", texto)) if info.get("exists", false) else Q.KINDS[tipo].tip
		(ui.dot as Label).add_theme_color_override("font_color", cor)


## Button text with a count: "Send configs (3) · last saved 12:05". `unix` = newest file time
## (UTC, 0 = unknown), shown in the local time.
static func configs_text(count: int, unix: int) -> String:
	var texto: String = "Send configs (%d)" % count
	if unix > 0:
		var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		texto += " · last saved %s" % Time.get_datetime_string_from_unix_time(unix + bias, true).substr(11, 5)
	return texto


func _say(text: String, color: String = "") -> void:
	if color.is_empty():
		_log.append_text(text + "\n")
	else:
		_log.append_text("[color=%s]%s[/color]\n" % [color, text])


# ======================================================================
# Changed files list
# ======================================================================

## The status lines worth showing: a .uid / .import next to its own file is hidden (it goes with it).
static func visible_changes(linhas: Array) -> Array:
	var caminhos: Dictionary = {}
	for par: Array in linhas:
		caminhos[par[1]] = true
	return linhas.filter(func(par: Array) -> bool:
		var p: String = par[1]
		var ext: String = p.get_extension()
		return not (ext in ["uid", "import"] and caminhos.has(p.get_basename())))


func _visiveis(linhas: Array) -> Array:
	return visible_changes(linhas)


## Status letter and color of a "git status --porcelain" code.
static func change_mark(codigo: String) -> Array:
	if "U" in codigo or codigo == "AA" or codigo == "DD":
		return ["!", S.ERROR, "Conflict"]
	if codigo == "??" or "A" in codigo:
		return ["+", S.OK, "New file"]
	if "D" in codigo:
		return ["−", S.ERROR, "Deleted"]
	if "R" in codigo:
		return ["R", Color("c58af9"), "Renamed"]
	return ["M", S.INFO, "Changed"]


func _mostrar_arquivos() -> void:
	_mostrar_historico()
	var linhas: Array = _visiveis(_info.get("arquivos", []))
	_contagem.text = ("%d BY YOU" % linhas.size()) if not linhas.is_empty() and _abas.current_tab == 0 else ""
	var configs: PackedStringArray = _info.get("configs_arquivos", PackedStringArray())
	var assinatura: String = str(linhas) + str(configs)
	if assinatura == _assinatura:
		return
	_assinatura = assinatura
	_arquivos.clear()
	var raiz: TreeItem = _arquivos.create_item()
	if linhas.is_empty():
		var vazio: TreeItem = _arquivos.create_item(raiz)
		vazio.set_text(1, "Nothing changed by you.")
		vazio.set_custom_color(1, S.TEXT_DIM)
		vazio.set_selectable(0, false)
		vazio.set_selectable(1, false)
		vazio.set_selectable(2, false)
		return
	linhas.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]).get_file() < str(b[1]).get_file())
	for par: Array in linhas:
		var caminho: String = par[1]
		var tipo: String = "config" if caminho in configs else S.file_kind(caminho)
		var k: Dictionary = S.FILE_KINDS[tipo]
		var marca: Array = change_mark(par[0])
		var item: TreeItem = _arquivos.create_item(raiz)
		item.set_text(0, k.tag)
		item.set_custom_color(0, k.color)
		item.set_custom_bg_color(0, Color(k.color, 0.13))
		item.set_text_alignment(0, HORIZONTAL_ALIGNMENT_CENTER)
		item.set_text(1, caminho.get_file())
		item.set_text(2, marca[0])
		item.set_custom_color(2, marca[1])
		item.set_text_alignment(2, HORIZONTAL_ALIGNMENT_CENTER)
		item.set_metadata(0, caminho)
		var dica: String = "%s\n%s · %s" % [caminho, marca[2], k.tag]
		if tipo == "config" and caminho in configs:
			dica += "\nSaved config: goes with Send configs%s." % (" and with Send" if _chk_configs.button_pressed else "")
		dica += "\nDouble-click to open."
		for c: int in 3:
			item.set_tooltip_text(c, dica)


## History tab: ↓ arrived (yellow, Pull to get it), ↑ yours not sent (blue), · synced. "you" for yours.
func _mostrar_historico() -> void:
	var lista: Array = _info.get("historico", [])
	var entrando: int = lista.filter(func(c: Dictionary) -> bool: return c.dir == "in").size()
	var saindo: int = lista.filter(func(c: Dictionary) -> bool: return c.dir == "out").size()
	var setas: String = " ".join(PackedStringArray(
			(["↓%d" % entrando] if entrando > 0 else []) + (["↑%d" % saindo] if saindo > 0 else [])))
	_abas.set_tab_title(1, "History  " + setas if setas != "" else "History")
	var assinatura: String = str(lista)
	if assinatura == _assinatura_hist:
		return
	_assinatura_hist = assinatura
	_historico.clear()
	var raiz: TreeItem = _historico.create_item()
	if lista.is_empty():
		var vazio: TreeItem = _historico.create_item(raiz)
		vazio.set_text(1, "No commits yet.")
		vazio.set_custom_color(1, S.TEXT_DIM)
		return
	var eu: String = G.user_name(_repo)
	for c: Dictionary in lista:
		var marca: Array = history_mark(c.dir)
		var item: TreeItem = _historico.create_item(raiz)
		item.set_text(0, marca[0])
		item.set_custom_color(0, marca[1])
		item.set_text_alignment(0, HORIZONTAL_ALIGNMENT_CENTER)
		item.set_text(1, c.subject)
		if c.dir == "":
			item.set_custom_color(1, Color(S.TEXT, 0.75))
		var quem: String = "you" if c.author == eu else str(c.author).get_slice(" ", 0)
		item.set_text(2, "%s · %s" % [quem, S.ago(float(c.unix)).trim_suffix(" ago")])
		item.set_custom_color(2, S.TEXT_DIM)
		item.set_text_alignment(2, HORIZONTAL_ALIGNMENT_RIGHT)
		item.set_metadata(0, c.hash)
		var dica: String = "%s\n%s · %s · %s\n%s\nDouble-click to see its files." % [c.subject, c.short, c.author,
				Time.get_datetime_string_from_unix_time(int(c.unix) + _fuso(), true), marca[2]]
		for col: int in 3:
			item.set_tooltip_text(col, dica)


## Mark, color and meaning of a history row ("in" / "out" / "").
static func history_mark(direcao: String) -> Array:
	match direcao:
		"in":
			return ["↓", S.PRIMARY, "Arrived: press Pull to get it."]
		"out":
			return ["↑", S.INFO, "Yours, not sent yet: press Send."]
	return ["·", S.TEXT_DIM, "On GitHub and here."]


func _fuso() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## Double-click a commit: its message and files go to the log (git show --stat, in the thread).
func _on_commit_ativado() -> void:
	var item: TreeItem = _historico.get_selected()
	if item == null or item.get_metadata(0) == null or _ocupado:
		return
	if _thread and _thread.is_started() and _thread.is_alive():
		return  # a git job is running: try again in a second
	_rodar(_job_commit.bind(str(item.get_metadata(0))))


func _job_commit(hash: String) -> void:
	var texto: String = G.out(_repo, ["show", "--stat", "--format=%h  %aN, %ad%n%s%n%b", "--date=format:%Y-%m-%d %H:%M", hash])
	_log_deferred("─".repeat(24), "#8ab4f8")
	_log_deferred(texto)


func _caminho_selecionado() -> String:
	var item: TreeItem = _arquivos.get_selected()
	return str(item.get_metadata(0)) if item and item.get_metadata(0) != null else ""


func _on_arquivo_ativado() -> void:
	var caminho: String = _caminho_selecionado()
	if caminho != "":
		open_file(_repo, caminho)


func _on_arquivo_clique(pos: Vector2, botao: int) -> void:
	if botao != MOUSE_BUTTON_RIGHT or _caminho_selecionado() == "":
		return
	_menu.position = Vector2i(_arquivos.get_screen_position() + pos)
	_menu.reset_size()
	_menu.popup()


func _on_menu(id: int) -> void:
	var caminho: String = _caminho_selecionado()
	if caminho == "":
		return
	match id:
		0:
			open_file(_repo, caminho)
		1:
			if Engine.is_editor_hint():
				EditorInterface.select_file("res://" + caminho)
		2:
			DisplayServer.clipboard_set(caminho)
			_say("Path copied: " + caminho)


## Opens a repo file the best way: scenes in the editor, scripts and shaders in their editors,
## resources and images in the Inspector, anything else (Aseprite, docs) in its own app.
static func open_file(repo: String, caminho: String) -> void:
	if not FileAccess.file_exists(repo.path_join(caminho)):
		return  # deleted: nothing to open
	var res: String = "res://" + caminho
	var ext: String = caminho.get_extension().to_lower()
	var no_editor: bool = Engine.is_editor_hint() and not caminho.begins_with(".")
	if no_editor and ext in ["tscn", "scn"]:
		EditorInterface.open_scene_from_path(res)
	elif no_editor and ext in ["gd", "gdshader", "gdshaderinc", "tres", "res", "png", "jpg", "webp", "svg", "wav", "ogg", "mp3", "ttf", "otf"] \
			and ResourceLoader.exists(res):
		var r: Resource = load(res)
		if r is Script:
			EditorInterface.edit_script(r as Script)
		else:
			EditorInterface.edit_resource(r)
	else:
		OS.shell_open(repo.path_join(caminho))
		return
	EditorInterface.select_file(res)


# ======================================================================
# Tasks no Send
# ======================================================================

## Lista as tasks abertas (as suas em andamento primeiro). Roda ao abrir a lista.
func _preencher_tasks() -> void:
	var escolhida: String = str(_task_pick.get_item_metadata(_task_pick.selected)) if _task_pick.selected > 0 else ""
	var eu: String = G.user_name(_repo)
	var itens: Array = Store.read_local(_repo).values().filter(func(t: Dictionary) -> bool:
		return t.get("type", "task") != "idea" and t.get("status", "backlog") != "done")
	itens.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _peso_task(a, eu) > _peso_task(b, eu))
	_task_pick.clear()
	_task_pick.add_item("No task")
	_task_pick.set_item_metadata(0, "")
	for t: Dictionary in itens:
		var marca: String = "▶ " if t.get("status") == "doing" else ""
		_task_pick.add_item("%s#%s  %s" % [marca, t.id, t.get("title", "")])
		_task_pick.set_item_metadata(_task_pick.item_count - 1, t.id)
		if t.id == escolhida:
			_task_pick.select(_task_pick.item_count - 1)


func _peso_task(t: Dictionary, eu: String) -> int:
	var peso: int = 0
	if t.get("assignee", "") == eu:
		peso += 2
	if t.get("status") == "doing":
		peso += 1
	return peso


func _task_escolhida() -> String:
	return str(_task_pick.get_item_metadata(_task_pick.selected)) if _task_pick.selected > 0 else ""


## Monta a mensagem a partir dos arquivos alterados (de graça, sem IA).
func _auto_mensagem() -> void:
	var mudou: PackedStringArray = []
	var novos: PackedStringArray = []
	var removidos: PackedStringArray = []
	var assets: int = 0
	var tasks: int = 0
	for par: Array in G.status_lines(_repo):
		var codigo: String = par[0]
		var caminho: String = par[1]
		var ext: String = caminho.get_extension()
		if caminho.begins_with(Store.DIR):
			tasks += 1
			continue
		if ext in ["uid", "import"]:
			continue
		if not ext in ["gd", "tscn", "gdshader", "gdshaderinc", "md", "cfg", "godot", "csv"]:
			assets += 1
			continue
		var nome: String = caminho.get_file().get_basename()
		if ext == "tscn":
			nome += " scene"
		elif ext in ["gdshader", "gdshaderinc"]:
			nome += " shader"
		elif ext == "md":
			nome += " doc"
		if "D" in codigo:
			removidos.append(nome)
		elif codigo == "??" or "A" in codigo:
			novos.append(nome)
		else:
			mudou.append(nome)
	var partes: PackedStringArray = []
	var id: String = _task_escolhida()
	if id != "":
		var t: Dictionary = Store.read_local(_repo).get(id, {})
		partes.append(t.get("title", "#" + id))
	if not mudou.is_empty():
		partes.append("Update " + _lista_curta(mudou))
	if not novos.is_empty():
		partes.append("New: " + _lista_curta(novos))
	if not removidos.is_empty():
		partes.append("Remove " + _lista_curta(removidos))
	if assets > 0:
		partes.append("Assets: %d file(s)" % assets)
	if tasks > 0 and partes.is_empty():
		partes.append("Update task board")
	_msg_edit.text = " · ".join(partes) if not partes.is_empty() else "Small changes"
	_msg_edit.caret_column = _msg_edit.text.length()


func _lista_curta(nomes: PackedStringArray) -> String:
	if nomes.size() <= 3:
		return ", ".join(nomes)
	return "%s +%d more" % [", ".join(nomes.slice(0, 3)), nomes.size() - 3]


# ======================================================================
# Botões
# ======================================================================

## silencioso = checagem automática: não limpa o registro nem trava os botões.
func _conferir(silencioso: bool) -> void:
	if not silencioso:
		_resultado = {}
		_comecar("Checking GitHub…", _job_check.bind(false))
		return
	if _ocupado or _conferindo:
		return
	_conferindo = true
	_mostrar_estado()
	_rodar(_job_check.bind(true))


func _on_pull_pressed() -> void:
	_salvar_cenas()
	_comecar("Pulling…", _job_pull)


func _salvar_cenas() -> void:
	if Engine.is_editor_hint():
		EditorInterface.save_all_scenes()


## Send: GPC Check, then the smoke, then the real send. Any failure stops in the alert.
## While its smoke runs, the same button cancels it.
func _on_push_pressed() -> void:
	if _qa_tipo != "" and _qa_enviar:
		_parar_qa()
		return
	if _ocupado or _qa_tipo != "":
		return
	_fechar_alerta()
	_salvar_cenas()
	var problemas: Array = _rodar_check()
	if problemas.is_empty():
		_depois_do_check()
		return
	var erros: int = problemas.filter(func(p: Dictionary) -> bool: return p.sev == "error").size()
	_mostrar_alerta(S.ERROR if erros > 0 else S.WARN,
			"GPC Check: %d problem(s)%s" % [problemas.size(), " (%d serious)" % erros if erros > 0 else ""],
			_linhas_check(problemas), _depois_do_check)


func _linhas_check(problemas: Array) -> PackedStringArray:
	var linhas: PackedStringArray = []
	for p: Dictionary in problemas:
		linhas.append(("✖ " if p.sev == "error" else "⚠ ") + Check.describe(p))
	return linhas


## Check passed (or "Send anyway"): smoke, unless it already passed after the last change.
func _depois_do_check() -> void:
	if not Q.has_runner(_repo, "smoke"):
		_enviar()
		return
	var smoke: Dictionary = Q.read_last(_repo, "smoke")
	if Q.smoke_still_good(smoke, _mudanca_mais_nova(), G.out(_repo, ["log", "-1", "--format=%ct"]).to_int()):
		_say("Smoke already passed at %s and nothing changed since: skipping it." % smoke.get("when", "?"), "#81c995")
		_enviar(false)
		return
	_rodar_qa("smoke", true)


## Newest modified time (unix) of the files changed by you (0 = none).
func _mudanca_mais_nova() -> int:
	var caminhos: PackedStringArray = []
	for par: Array in G.status_lines(_repo):
		caminhos.append(par[1])
	return newest_mtime(_repo, caminhos)


func _on_check_regras_pressed() -> void:
	if _ocupado or _qa_tipo != "":
		return
	_fechar_alerta()
	_salvar_cenas()
	var problemas: Array = _rodar_check()
	if problemas.is_empty():
		_resultado = _ok("No problems found", "Your changes follow the project rules.")
	else:
		_resultado = {"modo": Modo.AVISO, "cor": S.WARN, "titulo": "%d problem(s) found" % problemas.size(),
				"detalhe": "See the list below. Send still works."}
		_mostrar_alerta(S.WARN, "GPC Check: %d problem(s)" % problemas.size(), _linhas_check(problemas), Callable())
	_mostrar_estado()


## Roda o GPC Check e escreve o resultado no registro.
func _rodar_check() -> Array:
	_log.clear()
	_say("GPC Check…", "#8ab4f8")
	var problemas: Array = Check.run(_repo)
	if problemas.is_empty():
		_say("✔ No problems in your changes.", "#81c995")
	for p: Dictionary in problemas:
		_say(("✖ " if p.sev == "error" else "⚠ ") + Check.describe(p), "#f28b82" if p.sev == "error" else "#fcad70")
	return problemas


func _enviar(limpar_log: bool = false) -> void:
	var msg: String = _msg_edit.text.strip_edges()
	if msg.is_empty():
		msg = "Update by %s (%s)" % [G.user_name(_repo), Time.get_datetime_string_from_system(false, true)]
	# A marca da task no commit move a task sozinha no GPC Tasks.
	var id: String = _task_escolhida()
	if id != "":
		msg += " [done #%s]" % id if _task_done.button_pressed else " [#%s]" % id
	_comecar(ACAO_ENVIO, _job_push.bind(msg, _chk_configs.button_pressed), limpar_log)


func _on_configs_pressed() -> void:
	if _ocupado or _qa_tipo != "":
		return
	_salvar_cenas()
	_comecar(ACAO_CONFIGS, _job_configs)


func _configs_com_envio() -> bool:
	if not Engine.is_editor_hint():
		return false
	return bool(EditorInterface.get_editor_settings().get_project_metadata(META_SECAO, META_CONFIGS, false))


func _on_configs_com_envio(ligado: bool) -> void:
	if Engine.is_editor_hint():
		EditorInterface.get_editor_settings().set_project_metadata(META_SECAO, META_CONFIGS, ligado)
	_assinatura = ""  # file tooltips mention it
	_mostrar_estado()


func _on_help_pressed() -> void:
	DisplayServer.clipboard_set(str(_btn_help.get_meta("pedido", "")))
	_say("Request copied! Paste it (Ctrl+V) in the Claude chat.", "#ffe135")


## Começa um trabalho pedido pelo usuário. Se a checagem automática estiver rodando,
## o clique entra na fila e começa assim que ela acabar (o painel já mostra "trabalhando").
func _comecar(acao: String, job: Callable, limpar_log: bool = true) -> void:
	if _ocupado:
		return
	_ocupado = true
	_acao = acao
	_tempo = 0.0
	_resultado = {}
	if limpar_log:
		_log.clear()
	_say(acao, "#8ab4f8")
	_mostrar_estado()
	if _conferindo:
		_fila = job
	else:
		_rodar(job)


func _rodar(job: Callable) -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	_thread = Thread.new()
	# Com a trava: o GPC Tasks nunca roda git ao mesmo tempo que este painel.
	_thread.start(G.com_trava.bind(job))


# ======================================================================
# QA strip: smoke / QA runners (own thread, no git lock)
# ======================================================================

func _on_qa_pressed(tipo: String) -> void:
	if _qa_tipo == tipo:
		_parar_qa()
	elif _qa_tipo == "" and not _ocupado:
		_fechar_alerta()
		_log.clear()
		_rodar_qa(tipo, false)


## Starts a runner; `enviar` = Send is waiting for it (sends by itself when it passes).
func _rodar_qa(tipo: String, enviar: bool) -> void:
	_salvar_cenas()
	var proc: Dictionary = Q.start(_repo, tipo)
	if proc.is_empty():
		_say("Couldn't start %s (bash or the script is missing)." % Q.KINDS[tipo].script, "#f28b82")
		if enviar:
			_mostrar_alerta(S.WARN, "Couldn't run the smoke", PackedStringArray(), _enviar.bind(false))
		return
	_qa_tipo = tipo
	_qa_pid = proc.pid
	_qa_tempo = 0.0
	_qa_enviar = enviar
	_qa_cancelado = false
	_resultado = {}
	_say("Running %s (%s)…" % [Q.KINDS[tipo].name.to_lower(), Q.KINDS[tipo].script], "#8ab4f8")
	if _qa_thread and _qa_thread.is_started():
		_qa_thread.wait_to_finish()
	_qa_thread = Thread.new()
	_qa_thread.start(_job_qa.bind(proc))
	_mostrar_estado()


func _parar_qa() -> void:
	if _qa_tipo == "":
		return
	_qa_cancelado = true
	Q.stop(_qa_pid)
	_say("Stopping…", "#fcad70")


## Thread: streams the runner output to the log, then hands back the exit code and FALHA lines.
func _job_qa(proc: Dictionary) -> void:
	var pipe: FileAccess = proc.stdio
	var falhas: PackedStringArray = []
	while pipe.is_open() and pipe.get_error() == OK:
		var linha: String = G._corrigir_acentos(pipe.get_line()).trim_suffix("\r")
		if linha.strip_edges() == "":
			continue
		var cor: String = ""
		# A failed test line starts with FALHA ("  ok … 0 FALHA" is a passing one).
		if linha.strip_edges().begins_with("FALHA"):
			cor = "#f28b82"
			falhas.append(linha.strip_edges())
		elif "REGRESSÕES NOVAS" in linha or "TUDO OK" in linha:
			cor = "#81c995" if (": 0 " in linha or "TUDO OK" in linha) else "#f28b82"
		_log_deferred(linha, cor)
	var pid: int = proc.pid
	var espera: int = 0
	while OS.is_process_running(pid) and espera < 10000:
		OS.delay_msec(50)
		espera += 50
	_Entrega.chamar.call_deferred(weakref(self), &"_qa_terminou", [OS.get_process_exit_code(pid), falhas])


func _qa_terminou(codigo: int, falhas: PackedStringArray) -> void:
	if _qa_thread and _qa_thread.is_started():
		_qa_thread.wait_to_finish()
	var tipo: String = _qa_tipo
	var enviar: bool = _qa_enviar
	var segundos: int = int(_qa_tempo)
	_qa_tipo = ""
	_qa_pid = 0
	var nome: String = Q.KINDS[tipo].name
	var info: Dictionary = Q.read_last(_repo, tipo)
	_info[tipo] = info
	var novas: int = int(info.get("new", -1)) if int(info.get("unix", 0)) >= int(Time.get_unix_time_from_system()) - segundos - 5 else -1
	if _qa_cancelado:
		_resultado = {"modo": Modo.AVISO, "cor": S.WARN, "titulo": "%s stopped" % nome,
				"detalhe": "Nothing was sent." if enviar else "Run it again when you want."}
	elif codigo == 0 and novas <= 0:
		if enviar:
			_say("✔ Smoke ok (%ds). Sending…" % segundos, "#81c995")
			_mostrar_estado()
			_enviar(false)
			return
		_resultado = _ok("%s passed" % nome, "No new regressions (%ds)." % segundos)
	else:
		var n: int = novas if novas > 0 else codigo
		var linhas: PackedStringArray = info.get("lines", PackedStringArray()) if novas > 0 else falhas
		if linhas.is_empty():
			linhas = falhas
		var titulo: String = "%d new regression(s)" % n if n > 0 and n < 99 else "%s failed (code %d)" % [nome, codigo]
		_resultado = _erro("Not sent: smoke failed" if enviar else "%s: %s" % [nome, titulo],
				"Nothing was committed. See the alert below." if enviar else "See the alert and the log below.")
		_mostrar_alerta(S.ERROR, titulo, linhas, _enviar.bind(false) if enviar else Callable())
	_mostrar_estado()


# ======================================================================
# Trabalho (roda na thread)
# ======================================================================

## Baixa só a lista do que mudou (git fetch), sem mexer nos seus arquivos.
func _job_check(silencioso: bool) -> void:
	var f: Dictionary = G.run(_repo, ["fetch", "--quiet"])
	if f.code != 0:
		if not silencioso:
			_log_deferred(f.out, "#f28b82")
		_concluir.call_deferred(silencioso, _erro("Can't reach GitHub", "Check the internet and your GitHub login."))
		return
	if not silencioso:
		var lista: String = G.out(_repo, ["log", "--format=• %aN: %s", "-n", "15", "HEAD..@{u}"])
		if lista.is_empty():
			_log_deferred("Nothing new. You have everything.")
		else:
			_log_deferred("Updates from the team:")
			_log_deferred(lista)
	# Conferir não deixa resultado fixo: o cabeçalho mostra "up to date" ou "updates".
	_concluir.call_deferred(silencioso, {})


func _job_pull() -> void:
	if _pull_merge():
		_concluir.call_deferred(false, _ok("Done! Project updated", "Pulled at %s." % S.now_hhmm()))
	else:
		_concluir.call_deferred(false, _falha_pull())


## `com_configs` ("With Send" checked): the saved configs go first, in their own commit.
## Otherwise they stay out of the commit (they go only with Send configs).
func _job_push(msg: String, com_configs: bool) -> void:
	# Tasks já enviadas pelo Share não entram de novo no seu commit (o pull traz elas).
	Store.prepare_for_pull(_repo)
	if com_configs:
		var rc: Dictionary = G.send_configs(_repo, ["--no-push"])
		_log_deferred(rc.out, "" if rc.code == 0 else "#f28b82")
		if rc.code != 0:
			_concluir.call_deferred(false, _erro("Couldn't commit the configs", "See the log below."))
			return
	G.run(_repo, ["add", "-A"])
	var specs: PackedStringArray = G.config_pathspecs(_repo)
	if not specs.is_empty():
		G.run(_repo, ["reset", "-q", "--"] + Array(specs))
	if G.run(_repo, ["diff", "--cached", "--quiet"]).code == 0:
		_log_deferred("No new changes from you; just syncing.")
	else:
		var c: Dictionary = G.run(_repo, ["commit", "-m", msg])
		if c.code != 0:
			_log_deferred(c.out, "#f28b82")
			_concluir.call_deferred(false, _erro("Couldn't create the commit", "See the log below."))
			return
		_log_deferred("Commit created.")

	# Antes de enviar, junta com o que os outros já mandaram.
	if not _pull_merge():
		_concluir.call_deferred(false, _falha_pull())
		return

	var p: Dictionary = G.run(_repo, ["push"])
	if p.code != 0:
		_log_deferred(p.out, "#f28b82")
		_concluir.call_deferred(false, _erro("Couldn't send", "Check the internet and your GitHub login."))
		return
	_concluir.call_deferred(false, _ok("Sent!", "Sent at %s. The team can pull it now." % S.now_hhmm()))


## Runs tools/gpc/git/send_configs.sh (commit of the saved configs only, pull --rebase, push).
func _job_configs() -> void:
	var r: Dictionary = G.send_configs(_repo, [])
	_log_deferred(r.out, "" if r.code == 0 else "#f28b82")
	if r.code != 0:
		var falha: Dictionary = _erro("Couldn't send the configs", "See the log below.")
		falha.configs_texto = "Send configs: failed"
		_concluir.call_deferred(false, falha)
		return
	var n: int = maxi(r.count, 0)
	var feito: Dictionary = _ok("Configs sent!" if n > 0 else "No configs to send",
			"%d file(s) sent at %s." % [n, S.now_hhmm()] if n > 0 else "Nothing saved since the last send.")
	feito.configs_texto = "Send configs: %d sent" % n if n > 0 else "Send configs  (none changed)"
	_concluir.call_deferred(false, feito)


## git pull com merge. Se der conflito, desfaz o merge e avisa, para nada ficar quebrado.
## Primeiro tenta sem autostash: o git só mexe nos arquivos que vieram de fora. Com
## autostash ele guarda e devolve TODOS os arquivos alterados, e se um deles for do
## próprio plugin o Godot recarrega o script no meio da thread e o painel trava
## ("Internal script error"). O autostash fica só para quando é preciso (o git recusa
## porque você mexeu num arquivo que também veio de fora).
func _pull_merge() -> bool:
	_deu_conflito = false
	# Tasks já enviadas pelo Share (iguais ao GitHub) saem da frente; o pull traz de volta.
	Store.prepare_for_pull(_repo)
	var r: Dictionary = G.run(_repo, ["pull", "--no-rebase", "--no-edit"])
	if r.code != 0 and G.conflicted_files(_repo) == "":
		r = G.run(_repo, ["pull", "--no-rebase", "--autostash", "--no-edit"])
	_log_deferred(r.out.strip_edges())
	if r.code == 0:
		# O pull deu certo, mas devolver suas mudanças guardadas (autostash) pode dar
		# conflito: o git sai com "sucesso" e o arquivo fica com as marcas <<<< >>>>.
		var pendentes: String = G.conflicted_files(_repo)
		if pendentes == "":
			return true
		_deu_conflito = true
		_log_deferred("Pulled, but your unsaved changes clash with the team's in:", "#f28b82")
		_log_deferred(pendentes, "#f28b82")
		_log_deferred("Your version is kept safe in git stash.", "#f28b82")
		_mostrar_ajuda.call_deferred(_pedido_conflito(pendentes))
		return false
	var arquivos: String = G.conflicted_files(_repo)
	if arquivos != "":
		_deu_conflito = true
		G.run(_repo, ["merge", "--abort"])
		_log_deferred("Conflict: you and someone else changed the same file:", "#f28b82")
		_log_deferred(arquivos, "#f28b82")
		_log_deferred("The merge was undone, nothing was lost.", "#f28b82")
		_mostrar_ajuda.call_deferred(_pedido_conflito(arquivos))
	return false


func _falha_pull() -> Dictionary:
	if _deu_conflito:
		return {"modo": Modo.AVISO, "cor": S.WARN, "titulo": "Conflict: someone changed the same file",
				"detalhe": "Nothing was lost. Press \"Ask Dolabô to fix it\" and paste in the Claude chat."}
	return _erro("Couldn't pull", "See the log below.")


## Texto pronto para colar no chat do Claude, com tudo que ele precisa saber.
func _pedido_conflito(arquivos: String) -> String:
	var branch: String = G.out(_repo, ["rev-parse", "--abbrev-ref", "HEAD"])
	var upstream: String = G.out(_repo, ["rev-parse", "--abbrev-ref", "@{u}"])
	var deles: String = G.out(_repo, ["log", "--format=- %aN: %s", "-n", "10", "HEAD..@{u}"])
	var meus: String = G.out(_repo, ["log", "--format=- %s", "-n", "10", "@{u}..HEAD"])
	var linhas: PackedStringArray = [
		"Dolabô, I got a conflict pulling with GPC Git. The tool undid the merge, so the project is as it was.",
		"",
		"Branch: %s (pulling from %s)" % [branch, upstream],
		"Conflicted files:",
	]
	for a: String in arquivos.split("\n"):
		linhas.append("- " + a)
	linhas.append("")
	linhas.append("Team commits I'm pulling:")
	linhas.append(deles if deles != "" else "- (none)")
	linhas.append("My commits not sent yet:")
	linhas.append(meus if meus != "" else "- (none)")
	linhas.append("")
	linhas.append("Please: run git pull again (no rebase), resolve the conflicts keeping what both me and the team did (if they can't be combined, ask me), check in Godot that nothing broke, and commit the merge. Do NOT push: I'll review and send it with GPC.")
	return "\n".join(linhas)


## Branch, arquivos alterados, commits a puxar/enviar, configs e o último smoke/QA (sem internet).
func _coletar_info() -> Dictionary:
	var configs: Dictionary = G.send_configs(_repo, ["--dry-run"])
	var arquivos: PackedStringArray = configs.get("files", PackedStringArray())
	var qa: Dictionary = Q.read_last(_repo, "qa")
	var qa_commits: int = 0
	if qa.get("exists", false):
		qa_commits = G.out(_repo, ["rev-list", "--count", "--since=@%d" % int(qa.unix), "HEAD"]).to_int()
	return {
		"branch": G.out(_repo, ["rev-parse", "--abbrev-ref", "HEAD"]),
		"arquivos": G.status_lines(_repo),
		"atras": G.out(_repo, ["rev-list", "--count", "HEAD..@{u}"]).to_int(),
		"frente": G.out(_repo, ["rev-list", "--count", "@{u}..HEAD"]).to_int(),
		"configs": configs.count,
		"configs_arquivos": arquivos,
		"configs_hora": newest_mtime(_repo, arquivos),
		"historico": _coletar_historico(),
		"smoke": Q.read_last(_repo, "smoke"),
		"qa": qa,
		"qa_commits": qa_commits,
		"hora": S.now_hhmm(),
	}


## Last HISTORICO commits of HEAD and its upstream together (thread). Each: {hash, short, author,
## unix, subject, dir}: dir "in" = arrived, not pulled yet (↓); "out" = yours, not sent (↑); "" = synced.
func _coletar_historico() -> Array:
	var refs: Array = ["HEAD"]
	var entrando: PackedStringArray = []
	var saindo: PackedStringArray = []
	if G.has_upstream(_repo):
		refs.append("@{u}")
		entrando = G.out(_repo, ["rev-list", "HEAD..@{u}"]).split("\n", false)
		saindo = G.out(_repo, ["rev-list", "@{u}..HEAD"]).split("\n", false)
	var texto: String = G.out(_repo, ["log", "--topo-order", "-n", str(HISTORICO),
			"--format=%H%x1f%h%x1f%aN%x1f%ct%x1f%s"] + refs)
	return parse_history(texto, entrando, saindo)


## Parses `git log --format=%H%x1f%h%x1f%aN%x1f%ct%x1f%s` (pure: tested in tests/qa_strip_check.gd).
static func parse_history(texto: String, entrando: PackedStringArray, saindo: PackedStringArray) -> Array:
	var lista: Array = []
	for linha: String in texto.replace("\r", "").split("\n", false):
		var p: PackedStringArray = linha.split("\u001f")
		if p.size() < 5:
			continue
		var h: String = p[0].strip_edges()
		lista.append({"hash": h, "short": p[1], "author": p[2], "unix": p[3].to_int(),
				"subject": "\u001f".join(p.slice(4)),
				"dir": "in" if h in entrando else ("out" if h in saindo else "")})
	return lista


## Newest modified time (unix) of the repo files in `paths` (deleted ones are skipped; 0 = none).
static func newest_mtime(repo: String, paths: PackedStringArray) -> int:
	var hora: int = 0
	for f: String in paths:
		var caminho: String = repo.path_join(f)
		if FileAccess.file_exists(caminho):
			hora = maxi(hora, FileAccess.get_modified_time(caminho))
	return hora


func _log_deferred(text: String, color: String = "") -> void:
	if not text.is_empty():
		_say.call_deferred(text, color)


func _ok(titulo: String, detalhe: String) -> Dictionary:
	return {"modo": Modo.OK, "cor": S.OK, "titulo": titulo, "detalhe": detalhe}


func _erro(titulo: String, detalhe: String) -> Dictionary:
	return {"modo": Modo.ERRO, "cor": S.ERROR, "titulo": titulo, "detalhe": detalhe}


# ======================================================================
# Fim (volta para a thread principal)
# ======================================================================

## Chamado quando o trabalho do git acaba. Mostra o resultado NA HORA; depois, numa
## thread, atualiza os números (arquivos alterados, novidades) sem travar o editor.
func _concluir(silencioso: bool, resultado: Dictionary) -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	if not silencioso:
		_ocupado = false
		_resultado = resultado
		if not resultado.is_empty():
			var cor: String = "#" + (resultado.cor as Color).to_html(false)
			_say(("✔ " if resultado.modo == Modo.OK else "✖ ") + resultado.titulo, cor)
		if resultado.get("modo", Modo.OK) == Modo.OK:
			_btn_help.visible = false  # deu certo: não tem mais conflito
			if _acao == ACAO_ENVIO:
				_msg_edit.text = ""
				_task_done.button_pressed = false
		if _acao != "Checking GitHub…" and Engine.is_editor_hint():
			EditorInterface.get_resource_filesystem().scan()  # arquivos podem ter mudado
		if _acao != "Checking GitHub…":
			repo_changed.emit()
	else:
		_conferindo = false
		# Erro da checagem automática aparece, mas some sozinho quando a próxima der certo.
		if not resultado.is_empty() and _resultado.is_empty() and not _ocupado:
			_resultado = resultado
			_resultado.auto = true
		elif resultado.is_empty() and _resultado.get("auto", false):
			_resultado = {}
	_mostrar_estado()

	# Um clique que esperou a checagem automática: roda agora.
	if _fila.is_valid():
		var job: Callable = _fila
		_fila = Callable()
		_rodar(job)
		return
	if not _ocupado:
		_rodar(_job_info)


func _job_info() -> void:
	# Entrega pela classe de dentro, com referência fraca: se o painel foi fechado enquanto a
	# thread trabalhava (ex.: ao exportar, o editor descarrega o plugin), a entrega só é
	# ignorada, sem o erro de chamar _receber_info num objeto já liberado.
	_Entrega.entregar.call_deferred(weakref(self), _coletar_info())


func _receber_info(info: Dictionary) -> void:
	if _thread and _thread.is_started() and not _thread.is_alive():
		_thread.wait_to_finish()
	_info = info
	_mostrar_estado()


func _mostrar_ajuda(pedido: String) -> void:
	_btn_help.set_meta("pedido", pedido)
	_btn_help.visible = true


class _Entrega:
	static func entregar(ref: WeakRef, info: Dictionary) -> void:
		chamar(ref, &"_receber_info", [info])

	## Calls `metodo` on the panel only if it still exists (threads finishing after it closed).
	static func chamar(ref: WeakRef, metodo: StringName, args: Array) -> void:
		var painel: Object = ref.get_ref()
		if painel != null and is_instance_valid(painel):
			painel.callv(metodo, args)
