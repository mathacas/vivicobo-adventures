@tool
extends PanelContainer
## Painel "GPC Tasks": quadro de tasks da equipe (Backlog / In progress / Done),
## bugs e melhorias, ideias e quem está fazendo o quê.
## Os dados ficam em .gpc/tasks/ (Macro) e .gpc/internal/ (Interno) — veja gpc_tasks_store.gd.
## O sync com o GitHub é automático (gpc_tasks_sync.gd): qualquer mudança é enviada sozinha
## depois de alguns segundos, e a cada N minutos chega o que o outro mudou. "Share board"
## faz o mesmo na hora (e pode abrir a janela de login do GitHub).
## Ajustes: Project Settings > (Advanced) > gpc_tasks/sync. O visual vem do gpc_style.gd.

signal board_shared

const S = preload("res://addons/gpc_master_tool/gpc_style.gd")
const G = preload("res://addons/gpc_master_tool/gpc_git.gd")
const Store = preload("res://addons/gpc_master_tool/gpc_tasks_store.gd")
const Sync = preload("res://addons/gpc_master_tool/gpc_tasks_sync.gd")
const Cabecalho: GDScript = preload("res://addons/gpc_master_tool/gpc_status_header.gd")
const Modo = preload("res://addons/gpc_master_tool/gpc_status_icon.gd").Modo
const Avatares: GDScript = preload("res://addons/gpc_master_tool/gpc_avatars.gd")
## Tamanho das fotos no dropdown de responsável.
const ICONE_DROPDOWN: int = 20
## Item do dropdown que libera o campo para digitar um nome.
const OUTRO: String = "\u0001outro"

## De quantos em quantos segundos confere se alguém (ex.: o Warflin) gravou tarefas de fora.
const SEGUNDOS_DISCO: float = 3.0
## Primeiro sync depois de abrir o editor.
const SEGUNDOS_PRIMEIRO_SYNC: float = 2.0
## Quantas tasks prontas aparecem antes do "Show all".
const LIMITE_DONE: int = 8
## Width from which the 4 columns sit side by side (2 from half of it).
const LARGURA_COLUNAS: float = 820.0
## Board columns: the statuses plus the derived "To test" (Store.is_to_test: a doing card with
## test.state to_test / bug / fixed; never a status in the file).
const COLUNAS: Array[String] = ["backlog", "doing", "to_test", "done"]

const NOMES_STATUS: Dictionary = {"backlog": "Backlog", "doing": "In progress", "to_test": "To test", "done": "Done"}
const NOMES_TIPO: Dictionary = {"task": "Task", "bug": "Bug", "improvement": "Improvement", "idea": "Idea", "question": "Question"}
const NOMES_PRIORIDADE: Dictionary = {"1": "P1 high", "2": "P2 medium", "3": "P3 low"}
const NOMES_ESCOPO: Dictionary = {"macro": "Macro (synced)", "internal": "Internal (only here)"}
const CORES_TIPO: Dictionary = {
	"task": Color("8ab4f8"), "bug": Color("f28b82"), "improvement": Color("c58af9"), "idea": Color("fdd663"),
	"question": Color("78d9ec"),
}
const FILTROS: Array[String] = ["all", "task", "bug", "improvement", "question"]

var _repo: String
var _me: String
var _thread: Thread
var _carregando: bool = false
var _de_novo: bool = false  ## pediram recarregar enquanto carregava
var _buscar_main: bool = false  ## o próximo refresh também busca os commits do main
var _sincronizando: bool = false
var _sync_interativo: bool = false  ## o sync atual veio do botão (pode pedir login)
var _sync_pedido: int = 0  ## 0 nada, 1 automático, 2 manual: pedido enquanto a thread estava ocupada
var _espera: float = -1.0  ## segundos até o próximo sync automático (-1 = nenhum marcado)
var _disco: float = 0.0
var _assinatura: String = ""
var _tempo: float = 0.0
var _quadro: Dictionary = {}
var _sync: Dictionary = {}  ## resultado do último sync
var _ultimo_sync: String = ""  ## hh:mm do último sync que deu certo
var _filtro: String = "all"
var _mostrar_internas: bool = false
var _mostrar_todas_done: bool = false
var _avatares: Node  ## gpc_avatars.gd: fotos do GitHub
var _emails: Dictionary = {}  ## nome -> e-mail (vem do git log, para a foto)
var _redesenho_pedido: bool = false
var _timer_sync: Timer

# Interface
var _cab: Control  ## gpc_status_header.gd
var _btn_share: Button
var _equipe: VBoxContainer
var _titulo_equipe: Label
var _abas: TabBar
var _pagina_quadro: VBoxContainer
var _pagina_ideias: VBoxContainer
var _grade: GridContainer
var _colunas: Dictionary = {}  ## status -> {titulo: Label, lista: VBoxContainer}
var _lista_ideias: VBoxContainer

# Janelas
var _editor: ConfirmationDialog
var _ed_titulo: LineEdit
var _ed_tipo: OptionButton
var _ed_status: OptionButton
var _ed_prio: OptionButton
var _ed_escopo: OptionButton
var _ed_agente: Label
var _ed_resp: OptionButton
var _ed_resp_outro: LineEdit
var _ed_notas: TextEdit
var _ed_conflitos: VBoxContainer
var _ed_comentarios: VBoxContainer
var _ed_novo_comentario: LineEdit
var _editando: Dictionary = {}
var _editando_novo: bool = false
var _btn_apagar: Button
var _btn_print: Button
var _confirmar_apagar: ConfirmationDialog
var _dividir: ConfirmationDialog
var _div_texto: TextEdit
var _div_tipo: OptionButton
var _ideia_dividindo: Dictionary = {}


func _ready() -> void:
	_repo = ProjectSettings.globalize_path("res://")
	_me = G.user_name(_repo)
	Sync.registrar_ajustes()
	_avatares = Avatares.new()
	add_child(_avatares)
	_avatares.foto_chegou.connect(func(_email: String) -> void: _pedir_redesenho())
	_montar()
	_mostrar_estado()
	_timer_sync = Timer.new()
	_timer_sync.wait_time = Sync.minutos() * 60.0
	_timer_sync.timeout.connect(_sync_periodico)
	add_child(_timer_sync)
	_timer_sync.start()
	resized.connect(_ajustar_colunas)
	_assinatura = Sync.assinatura(_repo)
	refresh(false)
	# Ao abrir o editor: puxa o que o outro mudou (e envia o que ficou pendente).
	if Store.has_git(_repo) and Sync.auto_ligado():
		_espera = SEGUNDOS_PRIMEIRO_SYNC


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


func _process(delta: float) -> void:
	if _sincronizando:
		_tempo += delta
		_mostrar_estado()
	# Debounce: o sync automático sai alguns segundos depois da última mudança.
	if _espera >= 0.0:
		_espera -= delta
		if _espera < 0.0:
			_sincronizar(false)
	# Tarefas gravadas de fora do editor (ex.: o Warflin): relê e agenda o envio.
	_disco += delta
	if _disco >= SEGUNDOS_DISCO:
		_disco = 0.0
		var agora: String = Sync.assinatura(_repo)
		if agora != _assinatura:
			_assinatura = agora
			refresh(false)
			_agendar_sync()


# ======================================================================
# Carregar e sincronizar
# ======================================================================

## Recarrega o quadro. fetch = também busca os commits do main no GitHub (internet).
func refresh(fetch: bool = false) -> void:
	if _thread and _thread.is_alive():
		_de_novo = true
		return
	_carregando = true
	_mostrar_estado()
	_rodar(_job_carregar.bind(fetch))


func _job_carregar(fetch: bool) -> void:
	var quadro: Dictionary = Store.load_board(_repo, fetch)
	if quadro.get("git", false):
		quadro.pending = maxi(Sync.pendentes(_repo), 0)
		quadro.unsent = Sync.nao_enviados(_repo)
	_carregou.call_deferred(quadro)


func _carregou(quadro: Dictionary) -> void:
	_esperar_thread()
	_carregando = false
	_quadro = quadro
	_me = quadro.get("me", _me)
	_emails.clear()
	for p: Dictionary in quadro.get("people", []):
		_emails[p.name] = p.email
	_desenhar()
	_proximo_da_fila()


## Marca um sync automático para daqui a alguns segundos (cada mudança empurra o prazo).
func _agendar_sync() -> void:
	if Store.has_git(_repo) and Sync.auto_ligado():
		_espera = Sync.espera()


func _sync_periodico() -> void:
	_timer_sync.wait_time = Sync.minutos() * 60.0  # pega o ajuste novo, se mudou
	if Sync.auto_ligado():
		_sincronizar(false)
		# Também busca os commits do main (marcas [#id] e "quem está fazendo o quê").
		_buscar_main = true


## Botão "Share board" (e ⟳): sync agora, podendo abrir a janela de login do GitHub.
func _compartilhar() -> void:
	_sincronizar(true)


func _sincronizar(interativo: bool) -> void:
	if not Store.has_git(_repo):
		refresh(false)
		return
	if _sincronizando or (_thread and _thread.is_alive()):
		_sync_pedido = maxi(_sync_pedido, 2 if interativo else 1)
		return
	_espera = -1.0
	_sincronizando = true
	_sync_interativo = interativo
	_tempo = 0.0
	_mostrar_estado()
	_rodar(_job_sincronizar.bind(interativo))


func _job_sincronizar(interativo: bool) -> void:
	_sincronizou.call_deferred(Sync.sync(_repo, interativo))


func _sincronizou(r: Dictionary) -> void:
	_esperar_thread()
	_sincronizando = false
	_sync = r
	if r.get("ok", false):
		_ultimo_sync = S.now_hhmm()
		if r.get("enviou", 0) > 0:
			board_shared.emit()
	# O que o sync gravou no disco não conta como "mudança de fora".
	_assinatura = Sync.assinatura(_repo)
	refresh(_buscar_main)
	_buscar_main = false


## Depois de um trabalho: roda o que ficou pedido enquanto a thread estava ocupada.
func _proximo_da_fila() -> void:
	if _sync_pedido > 0:
		var interativo: bool = _sync_pedido == 2
		_sync_pedido = 0
		_sincronizar(interativo)
	elif _de_novo:
		_de_novo = false
		refresh(false)


func _rodar(job: Callable) -> void:
	_esperar_thread()
	_thread = Thread.new()
	# Com a trava: o GPC Git nunca roda git ao mesmo tempo que este painel.
	_thread.start(G.com_trava.bind(job))


func _esperar_thread() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


# ======================================================================
# Montar a interface
# ======================================================================

func _montar() -> void:
	S.setup_panel(self, 0)
	var raiz: VBoxContainer = VBoxContainer.new()
	raiz.add_theme_constant_override("separation", 0)
	add_child(raiz)
	# Status header (same as GPC Git): fixed height, stays on top while the board scrolls.
	_cab = Cabecalho.new()
	_cab.tooltip_text = "Warflin (the backlog chat) keeps this board organized. Click a card to edit it; ◀ ▶ move it between columns."
	raiz.add_child(_cab)
	var rolagem: ScrollContainer = ScrollContainer.new()
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raiz.add_child(rolagem)
	var margem: MarginContainer = MarginContainer.new()
	for lado: String in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, S.PAD if lado != "top" else 10)
	margem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.add_child(margem)
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.add_theme_constant_override("separation", S.GAP)
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margem.add_child(coluna)

	_btn_share = S.button("Share board", _compartilhar, true)
	S.shrink(_btn_share)
	_btn_share.tooltip_text = "Syncs the board now (it also syncs by itself). Only the task files go to GitHub, on their own branch: your game files and commits are never touched."
	coluna.add_child(_btn_share)

	# Equipe
	_titulo_equipe = S.section("Team")
	coluna.add_child(_titulo_equipe)
	_equipe = VBoxContainer.new()
	_equipe.add_theme_constant_override("separation", 6)
	coluna.add_child(_equipe)


	# Abas: quadro e ideias
	_abas = TabBar.new()
	_abas.add_tab("Board")
	_abas.add_tab("Ideas")
	_abas.tab_changed.connect(func(i: int) -> void:
		_pagina_quadro.visible = i == 0
		_pagina_ideias.visible = i == 1
	)
	coluna.add_child(_abas)

	# Página: quadro
	_pagina_quadro = VBoxContainer.new()
	_pagina_quadro.add_theme_constant_override("separation", S.GAP)
	coluna.add_child(_pagina_quadro)
	# Quebra em linhas quando o painel fica estreito (nada força largura).
	var barra_quadro: HFlowContainer = HFlowContainer.new()
	barra_quadro.add_theme_constant_override("h_separation", 8)
	barra_quadro.add_theme_constant_override("v_separation", 6)
	_pagina_quadro.add_child(barra_quadro)
	var filtro: OptionButton = S.option_button(["All types", "Tasks", "Bugs", "Improvements", "Questions"])
	S.shrink(filtro)
	filtro.custom_minimum_size.x = 90
	filtro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filtro.item_selected.connect(func(i: int) -> void:
		_filtro = FILTROS[i]
		_desenhar()
	)
	barra_quadro.add_child(filtro)
	# Internas (equipe de IA, só neste computador): escondidas por padrão.
	var internas: CheckButton = CheckButton.new()
	internas.text = "Internal"
	internas.tooltip_text = "Also show internal tasks (AI team, .gpc/internal). They never go to GitHub."
	internas.toggled.connect(func(ligado: bool) -> void:
		_mostrar_internas = ligado
		_desenhar())
	barra_quadro.add_child(internas)
	var novo: Button = S.button("+ New", _novo.bind("task"))
	S.paint_button(novo, S.PRIMARY, S.PRIMARY, S.PRIMARY_TEXT)
	novo.custom_minimum_size = Vector2(0, 32)
	barra_quadro.add_child(novo)
	_grade = GridContainer.new()
	_grade.columns = 1
	_grade.add_theme_constant_override("h_separation", S.GAP)
	_grade.add_theme_constant_override("v_separation", S.GAP)
	_pagina_quadro.add_child(_grade)
	for status: String in COLUNAS:
		var caixa: PanelContainer = S.well()
		caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caixa.size_flags_vertical = Control.SIZE_FILL
		_grade.add_child(caixa)
		var col: VBoxContainer = VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		caixa.add_child(col)
		var cab: Label = S.section(NOMES_STATUS[status])
		if status == "to_test":
			cab.add_theme_color_override("font_color", S.COLUMN_TO_TEST)
			cab.tooltip_text = "Cards waiting for your test (OK sends them to Done, Bug sends them back to the AI)."
			cab.mouse_filter = Control.MOUSE_FILTER_PASS
		col.add_child(cab)
		var lista: VBoxContainer = VBoxContainer.new()
		lista.add_theme_constant_override("separation", 6)
		col.add_child(lista)
		_colunas[status] = {"titulo": cab, "lista": lista}

	# Página: ideias
	_pagina_ideias = VBoxContainer.new()
	_pagina_ideias.add_theme_constant_override("separation", S.GAP)
	_pagina_ideias.visible = false
	coluna.add_child(_pagina_ideias)
	var nova_ideia: Button = S.button("+ New idea", _novo.bind("idea"))
	S.paint_button(nova_ideia, S.PRIMARY, S.PRIMARY, S.PRIMARY_TEXT)
	_pagina_ideias.add_child(nova_ideia)
	_pagina_ideias.add_child(S.label("Ideas are things we might do. Turn one into a task, or split it into several tasks.", 12, S.TEXT_DIM))
	_pagina_ideias.get_child(-1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista_ideias = VBoxContainer.new()
	_lista_ideias.add_theme_constant_override("separation", 6)
	_pagina_ideias.add_child(_lista_ideias)

	_montar_janelas()


func _ajustar_colunas() -> void:
	if _grade:
		_grade.columns = 4 if size.x >= LARGURA_COLUNAS else (2 if size.x >= LARGURA_COLUNAS / 2.0 else 1)


# ======================================================================
# Estado e desenho
# ======================================================================

func _mostrar_estado() -> void:
	var cor: Color = Color(1, 1, 1, 0.1)
	var pendentes: int = _quadro.get("pending", 0) + _quadro.get("unsent", 0)
	var minutos: int = int(Sync.minutos())
	var auto: bool = Sync.auto_ligado()
	var estado: String = str(_sync.get("estado", ""))
	var modo: int = Modo.OK
	var manchete: String = ""
	var detalhe: String = ""
	if _sincronizando:
		modo = Modo.GIRANDO
		manchete = "Syncing the board…"
		detalhe = "Sending and getting task changes (%ds). You can keep using Godot." % int(_tempo)
		cor = S.PRIMARY
	elif _quadro.is_empty():
		modo = Modo.GIRANDO
		manchete = "Reading the board…"
		detalhe = "Getting the team's tasks."
		cor = Color(1, 1, 1, 0.2)
	elif not _quadro.get("git", true) or estado == "local":
		# Sem git ou sem GitHub: tudo fica salvo só neste computador.
		modo = Modo.OK
		manchete = "Board saved on this computer"
		detalhe = "No GitHub set up, so nothing to sync."
		cor = S.OK
	elif estado == "offline":
		modo = Modo.AVISO
		manchete = "No internet"
		detalhe = "Your changes are saved here%s. Sends by itself when the internet is back (tries every %d min)." \
				% [" (%d waiting)" % pendentes if pendentes > 0 else "", minutos]
		cor = S.WARN
	elif estado == "auth":
		modo = Modo.AVISO
		manchete = "Couldn't log in to GitHub"
		detalhe = "Your changes are saved here. Press Share board to log in."
		cor = S.WARN
	elif estado == "error":
		modo = Modo.ERRO
		manchete = str(_sync.get("message", "Couldn't sync the board"))
		detalhe = str(_sync.get("out", "")).strip_edges().left(200)
		cor = S.ERROR
	elif pendentes > 0:
		modo = Modo.NOVIDADE
		manchete = "%d change(s) waiting to send" % pendentes
		detalhe = "Sending by itself in a few seconds." if auto else "Auto sync is off: press Share board."
		cor = S.PRIMARY
	else:
		modo = Modo.OK
		manchete = "Board synced"
		var quando: String = "Last sync %s. " % _ultimo_sync if _ultimo_sync != "" else ""
		detalhe = quando + ("Checks for changes every %d min." % minutos if auto else "Auto sync is off.")
		cor = S.OK
	if _carregando and not _quadro.is_empty() and not _sincronizando:
		detalhe += "\nRefreshing…"
	var meta: String = "synced " + _ultimo_sync if _ultimo_sync != "" else ""
	_cab.show_state(modo, cor, manchete, detalhe, meta, _sincronizando or _quadro.is_empty())
	_btn_share.visible = _quadro.get("git", true)
	_btn_share.disabled = _sincronizando
	_btn_share.text = "Share board  (%d)" % pendentes if pendentes > 0 else "Share board"


## Foto do GitHub da pessoa (pelo e-mail dos commits), ou null (mostra as iniciais).
func _foto_de(nome: String) -> Texture2D:
	return _avatares.foto(_emails.get(nome, "")) if _avatares else null


## Várias fotos chegam quase juntas: redesenha uma vez só, no fim do quadro.
func _pedir_redesenho() -> void:
	if _redesenho_pedido:
		return
	_redesenho_pedido = true
	(func() -> void:
		_redesenho_pedido = false
		if not _quadro.is_empty():
			_desenhar()
	).call_deferred()


func _desenhar() -> void:
	_mostrar_estado()
	_ajustar_colunas()
	_desenhar_equipe()
	_desenhar_quadro()
	_desenhar_ideias()


func _desenhar_equipe() -> void:
	# Clean: sem ninguém fazendo nada, esconde a seção Team inteira.
	_titulo_equipe.visible = not _quadro.get("team", []).is_empty()
	_limpar(_equipe)
	for p: Dictionary in _quadro.get("team", []).slice(0, 8):
		var linha: HBoxContainer = HBoxContainer.new()
		linha.add_theme_constant_override("separation", 8)
		_equipe.add_child(linha)
		linha.add_child(S.avatar(p.name, 26.0, _foto_de(p.name)))
		var textos: VBoxContainer = VBoxContainer.new()
		textos.add_theme_constant_override("separation", -2)
		textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(textos)
		textos.add_child(S.shrink(S.label(p.name + ("  (you)" if p.name == _me else ""), 13)))
		var detalhe: String
		if not p.doing.is_empty():
			var t: Dictionary = p.doing[0]
			detalhe = "On #%s %s" % [t.id, t.title]
			if p.doing.size() > 1:
				detalhe += "  +%d more" % (p.doing.size() - 1)
		elif p.last_at > 0:
			detalhe = "Last commit %s: %s" % [S.ago(p.last_at), p.last_msg]
		else:
			detalhe = "Nothing in progress"
		var rotulo: Label = S.label(detalhe, 11, S.TEXT_DIM)
		rotulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rotulo.clip_text = true
		textos.add_child(rotulo)


func _desenhar_quadro() -> void:
	for status: String in COLUNAS:
		var lista: VBoxContainer = _colunas[status].lista
		_limpar(lista)
		var itens: Array = _quadro.get("items", []).filter(func(t: Dictionary) -> bool:
			return t.type != "idea" and column_of(t) == status and (_filtro == "all" or t.type == _filtro) and _visivel(t))
		# Mercadola: prioridade primeiro (P1 no topo), depois as mexidas por último.
		itens.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a.get("priority", "2") != b.get("priority", "2"):
				return a.get("priority", "2") < b.get("priority", "2")
			return a.updated_at > b.updated_at)
		_colunas[status].titulo.text = "%s  ·  %d" % [NOMES_STATUS[status].to_upper(), itens.size()]
		var mostrar: Array = itens
		if status == "done" and not _mostrar_todas_done and itens.size() > LIMITE_DONE:
			mostrar = itens.slice(0, LIMITE_DONE)
		for t: Dictionary in mostrar:
			lista.add_child(_cartao(t))
		if mostrar.size() < itens.size():
			lista.add_child(S.small_button("Show all (%d)" % itens.size(), func() -> void:
				_mostrar_todas_done = true
				_desenhar_quadro()))
		if itens.is_empty():
			lista.add_child(S.label("Empty", 11, Color(1, 1, 1, 0.25)))


func _desenhar_ideias() -> void:
	_limpar(_lista_ideias)
	var ideias: Array = _quadro.get("items", []).filter(func(t: Dictionary) -> bool: return t.type == "idea" and _visivel(t))
	ideias.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		# Ideias ainda não usadas primeiro, depois as mais novas.
		if a.promoted_to.is_empty() != b.promoted_to.is_empty():
			return a.promoted_to.is_empty()
		return a.created_at > b.created_at)
	for ideia: Dictionary in ideias:
		_lista_ideias.add_child(_cartao_ideia(ideia))
	if ideias.is_empty():
		_lista_ideias.add_child(S.label("No ideas yet.", 12, Color(1, 1, 1, 0.3)))


## Cartão de uma task: faixa com a cor do tipo, título, id/tipo/responsável e setas.
func _cartao(t: Dictionary) -> PanelContainer:
	var cartao: PanelContainer = PanelContainer.new()
	var teste: Dictionary = t.get("test") if t.get("test") is Dictionary else {}
	var decisao: Dictionary = t.get("decision") if t.get("decision") is Dictionary else {}
	if not decisao.is_empty():
		cartao.add_theme_stylebox_override("panel", S.decision_card_box(str(decisao.get("answer", ""))))
	elif Store.is_to_test(t):
		cartao.add_theme_stylebox_override("panel", S.test_card_box(str(teste.get("state", "to_test"))))
	else:
		cartao.add_theme_stylebox_override("panel", S.box(S.CARD, CORES_TIPO[t.type], 0, S.RADIUS, 2, 8))
	cartao.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cartao.tooltip_text = "Click to edit"
	cartao.gui_input.connect(_clique_editar.bind(t))
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	cartao.add_child(col)
	var titulo: Label = S.label(t.title if t.title != "" else "(no title)", 13)
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(titulo)
	_cartao_extras(t, col, teste, decisao)
	var meta: PackedStringArray = ["#" + t.id, "P" + str(t.get("priority", "2")), NOMES_TIPO[t.type]]
	if t.assignee != "":
		meta.append(t.assignee)
	if not t.get("commits", []).is_empty():
		meta.append("%d commit(s)" % t.commits.size())
	if t.get("shot", "") != "":
		meta.append("screenshot")
	if t.get("agent", "") != "":
		meta.append("AI: " + str(t.agent))
	if not t.get("comments", []).is_empty():
		meta.append("💬 %d" % t.comments.size())
	if t.get("scope", "macro") == "internal":
		meta.append("internal")
	if not t.get("conflicts", []).is_empty():
		meta.append("⚠ conflict")
		cartao.tooltip_text = "Two people changed this at the same time. Click to choose a version."
	var rodape: HBoxContainer = HBoxContainer.new()
	rodape.add_theme_constant_override("separation", 6)
	col.add_child(rodape)
	if t.assignee != "":
		rodape.add_child(S.avatar(t.assignee, 18.0, _foto_de(t.assignee)))
	var info: Label = S.label("  ·  ".join(meta), 11, Color(CORES_TIPO[t.type], 0.8))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rodape.add_child(info)
	var i: int = Store.STATUSES.find(t.status)
	if i > 0:
		rodape.add_child(S.small_button("◀", _mover.bind(t, Store.STATUSES[i - 1]), "Move to " + NOMES_STATUS[Store.STATUSES[i - 1]]))
	if i < Store.STATUSES.size() - 1:
		rodape.add_child(S.small_button("▶", _mover.bind(t, Store.STATUSES[i + 1]), "Move to " + NOMES_STATUS[Store.STATUSES[i + 1]]))
	if t.group != "":
		var grupo: Label = S.label(t.group, 10, S.TEXT_DIM)
		grupo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(grupo)
	return cartao


## Board column of a card: its status, or the derived "to_test" (Store.is_to_test).
static func column_of(t: Dictionary) -> String:
	return "to_test" if Store.is_to_test(t) else str(t.get("status", "backlog"))


## The format-2 parts of a card (planos/ferramentas-gpc.md 1.4): decision buttons, test state with
## OK / Bug, scene buttons and the checklist of the notes. Every click writes by patch (Store.patch /
## Store.set_check), so the CLI's writes in between are never lost.
func _cartao_extras(t: Dictionary, col: VBoxContainer, teste: Dictionary, decisao: Dictionary) -> void:
	if not decisao.is_empty():
		var resposta: String = str(decisao.get("answer", ""))
		var opcoes: Array = S.DECISION_OPTIONS.get(str(decisao.get("options", "yes_no")), S.DECISION_OPTIONS.yes_no)
		var linha: HBoxContainer = HBoxContainer.new()
		linha.add_theme_constant_override("separation", 6)
		for k: int in opcoes.size():
			var op: Dictionary = opcoes[k]
			var escolhida: bool = resposta == op.answer
			linha.add_child(S.decision_button(op.text, _responder.bind(t.id, str(op.answer)), k == 0,
					escolhida, resposta != "" and not escolhida))
		col.add_child(linha)
		if resposta != "":
			col.add_child(S.answered_by(str(decisao.get("by", "")), float(decisao.get("at", 0))))
	var mostra_teste: bool = not teste.is_empty() and (Store.is_to_test(t) or str(teste.get("state", "")) == "ok")
	if mostra_teste:
		var estado: String = str(teste.get("state", "to_test"))
		var topo: HBoxContainer = HBoxContainer.new()
		topo.add_theme_constant_override("separation", 6)
		topo.add_child(S.state_chip(estado, int(teste.get("round", 1))))
		var espaco: Control = Control.new()
		espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		espaco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		topo.add_child(espaco)
		if str(t.get("scene", "")) != "":
			topo.add_child(S.scene_buttons(str(t.scene), _abrir_cena.bind(str(t.scene)), _rodar_cena.bind(str(t.scene))))
		col.add_child(topo)
	elif str(t.get("scene", "")) != "" and Store.checklist(str(t.get("notes", ""))).size() > 0:
		col.add_child(S.scene_buttons(str(t.scene), _abrir_cena.bind(str(t.scene)), _rodar_cena.bind(str(t.scene))))
	var lista: Array[Dictionary] = Store.checklist(str(t.get("notes", "")))
	if not lista.is_empty():
		var conta: Dictionary = Store.checklist_count(str(t.notes))
		col.add_child(S.check_progress(int(conta.done), int(conta.total), int(conta.bugs)))
		for e: Dictionary in lista:
			var marca: String = str(e.mark)
			col.add_child(S.check_row(marca, str(e.text), _marcar.bind(t.id, int(e.line), "x" if marca != "x" else " ", str(e.text)),
					_marcar.bind(t.id, int(e.line), "!", str(e.text))))
	if Store.is_to_test(t):
		var botoes: HBoxContainer = HBoxContainer.new()
		botoes.add_theme_constant_override("separation", 6)
		botoes.add_child(S.test_button("✓ OK", _testar.bind(t.id, "ok"), S.TEST_OK))
		botoes.add_child(S.test_button("! Bug", _testar.bind(t.id, "bug"), S.TEST_BUG))
		col.add_child(botoes)
	elif mostra_teste:
		col.add_child(S.answered_by(str(teste.get("by", "")), float(teste.get("at", 0))))


## Test result: OK = test ok + Done; Bug = test bug (stays in To test, orange, back to the AI).
func _testar(id: String, estado: String) -> void:
	var item: Dictionary = _todos_por_id().get(id, {})
	var teste: Dictionary = (item.get("test") as Dictionary).duplicate() if item.get("test") is Dictionary else {}
	teste.state = estado
	teste.at = int(Time.get_unix_time_from_system())
	teste.by = _me
	var changes: Dictionary = {"test": teste}
	if estado == "ok":
		changes.status = "done"
	Store.patch(_repo, id, changes)
	_depois_de_mudar()


## Decision answer; the same answer again undoes it (answer "", back to In progress).
func _responder(id: String, resposta: String) -> void:
	var item: Dictionary = _todos_por_id().get(id, {})
	var d: Dictionary = (item.get("decision") as Dictionary).duplicate() if item.get("decision") is Dictionary else {}
	var desfaz: bool = str(d.get("answer", "")) == resposta
	d.answer = "" if desfaz else resposta
	d.at = int(Time.get_unix_time_from_system())
	d.by = _me
	Store.patch(_repo, id, {"decision": d, "status": "doing" if desfaz else "done"})
	_depois_de_mudar()


## A checklist mark. "!" also puts a test card in bug (same write).
func _marcar(id: String, linha: int, marca: String, texto: String) -> void:
	var item: Dictionary = _todos_por_id().get(id, {})
	var extra: Dictionary = {}
	if marca == "!" and item.get("test") is Dictionary:
		var teste: Dictionary = (item.test as Dictionary).duplicate()
		teste.state = "bug"
		teste.at = int(Time.get_unix_time_from_system())
		teste.by = _me
		extra.test = teste
	if not Store.set_check(_repo, id, linha, marca, texto, extra):
		push_warning("GPC Tasks: the checklist line changed meanwhile; the board reloads.")
	_depois_de_mudar()


func _abrir_cena(cena: String) -> void:
	if ResourceLoader.exists(cena):
		EditorInterface.open_scene_from_path(cena)
	else:
		push_warning("GPC Tasks: scene not found: " + cena)


func _rodar_cena(cena: String) -> void:
	if ResourceLoader.exists(cena):
		EditorInterface.play_custom_scene(cena)
	else:
		push_warning("GPC Tasks: scene not found: " + cena)


func _cartao_ideia(ideia: Dictionary) -> PanelContainer:
	var usada: bool = not ideia.promoted_to.is_empty()
	var cartao: PanelContainer = PanelContainer.new()
	cartao.add_theme_stylebox_override("panel", S.box(S.CARD, CORES_TIPO.idea, 0, S.RADIUS, 2, 8))
	cartao.modulate.a = 0.55 if usada else 1.0
	cartao.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cartao.gui_input.connect(_clique_editar.bind(ideia))
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	cartao.add_child(col)
	var titulo: Label = S.label(ideia.title if ideia.title != "" else "(no title)", 13)
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(titulo)
	if ideia.notes != "":
		var notas: Label = S.label(ideia.notes, 12, S.TEXT_DIM)
		notas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notas.max_lines_visible = 3
		notas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(notas)
	var meta: String = "by %s · %s" % [ideia.created_by, S.ago(ideia.created_at)]
	if usada:
		meta += "  ·  became " + ", ".join(ideia.promoted_to.map(func(id: Variant) -> String: return "#" + str(id)))
	var info: Label = S.label(meta, 11, Color(CORES_TIPO.idea, 0.8))
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(info)
	var botoes: HBoxContainer = HBoxContainer.new()
	botoes.add_theme_constant_override("separation", 6)
	col.add_child(botoes)
	botoes.add_child(S.small_button("Make task", _ideia_para_task.bind(ideia), "Creates one task from this idea"))
	botoes.add_child(S.small_button("Split into tasks…", _abrir_dividir.bind(ideia), "Creates several tasks (one per line) from this idea"))
	return cartao


func _limpar(no: Node) -> void:
	for filho: Node in no.get_children():
		no.remove_child(filho)
		filho.queue_free()


# ======================================================================
# Ações
# ======================================================================

func _salvar(item: Dictionary) -> void:
	Store.save(_repo, item)
	_depois_de_mudar()


## Toda mudança no quadro: relê e agenda o envio automático (debounce).
func _depois_de_mudar() -> void:
	_assinatura = Sync.assinatura(_repo)
	refresh(false)
	_agendar_sync()


func _mover(t: Dictionary, status: String) -> void:
	t.status = status
	# Começou a fazer e ninguém pegou? Fica com você.
	if status == "doing" and t.assignee == "":
		t.assignee = _me
	_salvar(t)


func _todos_por_id() -> Dictionary:
	var por_id: Dictionary = {}
	for t: Dictionary in _quadro.get("items", []):
		por_id[t.id] = t
	por_id.merge(Store.read_local(_repo))
	return por_id


func _novo(tipo: String) -> void:
	_abrir_editor(Store.new_item(_repo, tipo, _me, _todos_por_id()), true)


func _ideia_para_task(ideia: Dictionary) -> void:
	var task: Dictionary = Store.new_item(_repo, "task", _me, _todos_por_id())
	task.title = ideia.title
	task.notes = ideia.notes
	task.from_idea = ideia.id
	task.scope = ideia.get("scope", "macro")
	Store.save(_repo, task)
	ideia.promoted_to.append(task.id)
	_salvar(ideia)


func _clique_editar(evento: InputEvent, item: Dictionary) -> void:
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		_abrir_editor(item, false)


# ======================================================================
# Janelas (editar, apagar, dividir ideia)
# ======================================================================

func _montar_janelas() -> void:
	_editor = ConfirmationDialog.new()
	_editor.ok_button_text = "Save"
	_editor.min_size = Vector2i(440, 0)
	add_child(_editor)
	var form: VBoxContainer = VBoxContainer.new()
	form.add_theme_constant_override("separation", 6)
	_editor.add_child(form)
	form.add_child(S.section("Title"))
	_ed_titulo = S.line_edit("What needs to be done?")
	form.add_child(_ed_titulo)
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	form.add_child(linha)
	var col_tipo: VBoxContainer = VBoxContainer.new()
	col_tipo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(col_tipo)
	col_tipo.add_child(S.section("Type"))
	_ed_tipo = S.option_button(Store.TYPES.map(func(t: String) -> String: return NOMES_TIPO[t]))
	_ed_tipo.item_selected.connect(func(_i: int) -> void: _ed_status.disabled = Store.TYPES[_ed_tipo.selected] == "idea")
	col_tipo.add_child(_ed_tipo)
	var col_status: VBoxContainer = VBoxContainer.new()
	col_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(col_status)
	col_status.add_child(S.section("Status"))
	_ed_status = S.option_button(Store.STATUSES.map(func(s: String) -> String: return NOMES_STATUS[s]))
	col_status.add_child(_ed_status)
	var col_prio: VBoxContainer = VBoxContainer.new()
	col_prio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(col_prio)
	col_prio.add_child(S.section("Priority"))
	_ed_prio = S.option_button(Store.PRIORITIES.map(func(p: String) -> String: return NOMES_PRIORIDADE[p]))
	col_prio.add_child(_ed_prio)
	form.add_child(S.section("Who is doing it"))
	var linha_resp: HBoxContainer = HBoxContainer.new()
	linha_resp.add_theme_constant_override("separation", 8)
	form.add_child(linha_resp)
	# Dropdown com todo mundo do Git (e a foto do GitHub). "Someone else…" libera o campo
	# de texto, para quem ainda não fez commit.
	_ed_resp = S.option_button([])
	_ed_resp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ed_resp.add_theme_constant_override("icon_max_width", ICONE_DROPDOWN)
	_ed_resp.get_popup().add_theme_constant_override("icon_max_width", ICONE_DROPDOWN)
	_ed_resp.item_selected.connect(func(_i: int) -> void: _mostrar_outro())
	linha_resp.add_child(_ed_resp)
	linha_resp.add_child(S.button("Me", func() -> void:
		_selecionar_resp(_me)
		_mostrar_outro()))
	_ed_resp_outro = S.line_edit("Type a name")
	_ed_resp_outro.visible = false
	form.add_child(_ed_resp_outro)
	form.add_child(S.section("Notes"))
	_ed_notas = TextEdit.new()
	_ed_notas.custom_minimum_size = Vector2(0, 110)
	_ed_notas.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_ed_notas.placeholder_text = "Details, steps to reproduce a bug, links…"
	form.add_child(_ed_notas)
	var linha_escopo: HBoxContainer = HBoxContainer.new()
	linha_escopo.add_theme_constant_override("separation", 8)
	form.add_child(linha_escopo)
	_ed_escopo = S.option_button(Store.SCOPES.map(func(s: String) -> String: return NOMES_ESCOPO[s]))
	_ed_escopo.tooltip_text = "Macro: synced with the team on GitHub.\nInternal: AI team only, stays on this computer."
	linha_escopo.add_child(_ed_escopo)
	_ed_agente = S.label("", 11, S.TEXT_DIM)
	_ed_agente.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_escopo.add_child(_ed_agente)
	_btn_print = S.button("Open screenshot", _abrir_print)
	_btn_print.tooltip_text = "Opens the screenshot taken when this was reported (Ctrl+B)."
	form.add_child(_btn_print)
	# Conflito de sync: as versões que perderam, para escolher.
	_ed_conflitos = VBoxContainer.new()
	_ed_conflitos.add_theme_constant_override("separation", 4)
	form.add_child(_ed_conflitos)
	# Comentários (autor + data). Só acrescenta; sincronizam com o board.
	form.add_child(S.section("Comments"))
	_ed_comentarios = VBoxContainer.new()
	_ed_comentarios.add_theme_constant_override("separation", 4)
	form.add_child(_ed_comentarios)
	var linha_com: HBoxContainer = HBoxContainer.new()
	linha_com.add_theme_constant_override("separation", 8)
	form.add_child(linha_com)
	_ed_novo_comentario = S.line_edit("Write a comment…")
	_ed_novo_comentario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ed_novo_comentario.text_submitted.connect(func(_t: String) -> void: _comentar())
	linha_com.add_child(_ed_novo_comentario)
	linha_com.add_child(S.button("Comment", _comentar))
	_btn_apagar = _editor.add_button("Delete", true, "delete")
	_editor.confirmed.connect(_salvar_editor)
	_editor.custom_action.connect(func(acao: StringName) -> void:
		if acao == "delete":
			_editor.hide()
			_confirmar_apagar.dialog_text = "Delete #%s \"%s\"?" % [_editando.id, _editando.title]
			_confirmar_apagar.popup_centered())

	_confirmar_apagar = ConfirmationDialog.new()
	_confirmar_apagar.ok_button_text = "Delete"
	_confirmar_apagar.confirmed.connect(func() -> void:
		Store.delete(_repo, _editando.id)
		_depois_de_mudar())
	add_child(_confirmar_apagar)

	_dividir = ConfirmationDialog.new()
	_dividir.title = "Split idea into tasks"
	_dividir.ok_button_text = "Create tasks"
	_dividir.min_size = Vector2i(440, 0)
	add_child(_dividir)
	var form_div: VBoxContainer = VBoxContainer.new()
	form_div.add_theme_constant_override("separation", 6)
	_dividir.add_child(form_div)
	form_div.add_child(S.section("One task per line"))
	_div_texto = TextEdit.new()
	_div_texto.custom_minimum_size = Vector2(0, 150)
	_div_texto.placeholder_text = "Shop screen layout\nBuy button and prices\nSave purchases"
	form_div.add_child(_div_texto)
	form_div.add_child(S.section("Type"))
	_div_tipo = S.option_button(["Task", "Bug", "Improvement"])
	form_div.add_child(_div_tipo)
	_dividir.confirmed.connect(_criar_divididas)


func _abrir_editor(item: Dictionary, novo: bool) -> void:
	_editando = item
	_editor.title = "New %s" % NOMES_TIPO[item.type].to_lower() if novo else "Edit #%s" % item.id
	_ed_titulo.text = item.title
	_ed_tipo.select(Store.TYPES.find(item.type))
	_ed_status.select(Store.STATUSES.find(item.status))
	_ed_status.disabled = item.type == "idea"
	_ed_prio.select(maxi(Store.PRIORITIES.find(str(item.get("priority", "2"))), 0))
	_preencher_resp(item.assignee)
	_ed_notas.text = item.notes
	_btn_apagar.visible = not novo  # "Delete" só para o que já existe
	_btn_print.visible = item.get("shot", "") != ""
	var tem_arquivo: bool = FileAccess.file_exists(Store.shot_path(_repo, item.id))
	_btn_print.disabled = not tem_arquivo
	_btn_print.text = "Open screenshot" if tem_arquivo else "Screenshot: arrives with the next sync"
	_editando_novo = novo
	_ed_escopo.select(maxi(Store.SCOPES.find(str(item.get("scope", "macro"))), 0))
	_ed_agente.text = "AI: " + str(item.agent) if str(item.get("agent", "")) != "" else ""
	_ed_novo_comentario.text = ""
	_desenhar_comentarios()
	_desenhar_conflitos()
	_editor.reset_size()
	_editor.popup_centered()
	_ed_titulo.grab_focus()


func _desenhar_comentarios() -> void:
	_limpar(_ed_comentarios)
	var lista: Array = _editando.get("comments", [])
	if lista.is_empty():
		_ed_comentarios.add_child(S.label("No comments yet.", 11, Color(1, 1, 1, 0.3)))
	for c: Variant in lista:
		if not c is Dictionary:
			continue
		var autor: String = str(c.get("author", "?"))
		if str(c.get("agent", "")) != "":
			autor += " (AI: %s)" % c.agent
		var cab: Label = S.label("%s · %s" % [autor, S.ago(float(c.get("at", 0)))], 11, S.TEXT_DIM)
		_ed_comentarios.add_child(cab)
		var texto: Label = S.label(str(c.get("text", "")), 12)
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_ed_comentarios.add_child(texto)


## Conflito de sync: mostra cada valor que perdeu, com "Use this" (troca pelo valor) e
## "Keep current" (descarta esse aviso). Nada some sem você escolher.
func _desenhar_conflitos() -> void:
	_limpar(_ed_conflitos)
	var lista: Array = _editando.get("conflicts", [])
	if lista.is_empty():
		return
	var aviso: Label = S.label("⚠ Changed in two places at once. The board kept the newest; the other version is below.", 12, S.WARN)
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ed_conflitos.add_child(aviso)
	for i: int in lista.size():
		var c: Variant = lista[i]
		if not c is Dictionary:
			continue
		var campos: Dictionary = c.get("fields", {})
		for campo: String in campos:
			var valor: String = str(campos[campo])
			var linha: Label = S.label("%s (%s, %s): %s" % [campo, str(c.get("author", "?")), S.ago(float(c.get("at", 0))), valor.left(300)], 11, S.TEXT)
			linha.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_ed_conflitos.add_child(linha)
		var botoes: HBoxContainer = HBoxContainer.new()
		botoes.add_theme_constant_override("separation", 6)
		_ed_conflitos.add_child(botoes)
		botoes.add_child(S.small_button("Use this", _resolver_conflito.bind(i, true), "Use these values (saves now)"))
		botoes.add_child(S.small_button("Keep current", _resolver_conflito.bind(i, false), "Discard this other version (saves now)"))


func _resolver_conflito(i: int, usar: bool) -> void:
	var lista: Array = _editando.get("conflicts", [])
	if i >= lista.size():
		return
	var c: Dictionary = lista[i]
	if usar:
		for campo: String in c.get("fields", {}):
			_editando[campo] = c.fields[campo]
	lista.remove_at(i)
	_editando.conflicts = lista
	_salvar(_editando)
	_abrir_editor(_editando, false)


func _comentar() -> void:
	var texto: String = _ed_novo_comentario.text.strip_edges()
	if texto == "" or _editando.is_empty():
		return
	if not _editando.get("comments") is Array:
		_editando.comments = []
	_editando.comments.append(Store.new_comment(_editando, _me, texto))
	_ed_novo_comentario.text = ""
	_desenhar_comentarios()
	_editor.reset_size()
	# Tarefa nova: o comentário vai junto quando você clicar em Save.
	if not _editando_novo:
		_salvar(_editando)


## Monta o dropdown de responsável: ninguém, cada pessoa (com foto) e "Someone else…".
## O nome de cada item fica no metadata (o texto pode ter "(you)").
func _preencher_resp(atual: String) -> void:
	_ed_resp.clear()
	_ed_resp.add_item("Nobody yet")
	_ed_resp.set_item_metadata(0, "")
	var nomes: Array = []
	for p: Dictionary in _quadro.get("people", []):
		nomes.append(p.name)
	if nomes.is_empty():
		nomes.append(_me)
	# Nome digitado antes (alguém que ainda não fez commit) continua na lista.
	if atual != "" and not atual in nomes:
		nomes.append(atual)
	for nome: String in nomes:
		var foto: Texture2D = _foto_de(nome)
		var texto: String = nome + ("  (you)" if nome == _me else "")
		_ed_resp.add_icon_item(foto if foto else Avatares.circulo(nome), texto)
		_ed_resp.set_item_metadata(_ed_resp.item_count - 1, nome)
	_ed_resp.add_item("Someone else…")
	_ed_resp.set_item_metadata(_ed_resp.item_count - 1, OUTRO)
	_ed_resp_outro.text = ""
	_selecionar_resp(atual)
	_mostrar_outro()


func _selecionar_resp(nome: String) -> void:
	for i: int in _ed_resp.item_count:
		if _ed_resp.get_item_metadata(i) == nome:
			_ed_resp.select(i)
			return
	_ed_resp.select(0)


func _mostrar_outro() -> void:
	var outro: bool = _ed_resp.get_selected_metadata() == OUTRO
	_ed_resp_outro.visible = outro
	if outro:
		_ed_resp_outro.grab_focus.call_deferred()
	# A janela encolhe/cresce com o campo extra.
	_editor.reset_size()


func _resp_escolhido() -> String:
	var escolhido: Variant = _ed_resp.get_selected_metadata()
	if escolhido == OUTRO:
		return _ed_resp_outro.text.strip_edges()
	return str(escolhido) if escolhido != null else ""


func _abrir_print() -> void:
	OS.shell_open(Store.shot_path(_repo, _editando.id))


func _salvar_editor() -> void:
	if _ed_titulo.text.strip_edges() == "":
		return
	_editando.title = _ed_titulo.text.strip_edges()
	_editando.type = Store.TYPES[_ed_tipo.selected]
	_editando.status = Store.STATUSES[_ed_status.selected]
	_editando.priority = Store.PRIORITIES[_ed_prio.selected]
	_editando.assignee = _resp_escolhido()
	_editando.notes = _ed_notas.text.strip_edges()
	_editando.scope = Store.SCOPES[_ed_escopo.selected]
	if _editando.status == "doing" and _editando.assignee == "" and _editando.type != "idea":
		_editando.assignee = _me
	_salvar(_editando)


func _abrir_dividir(ideia: Dictionary) -> void:
	_ideia_dividindo = ideia
	_div_texto.text = ""
	_dividir.popup_centered()
	_div_texto.grab_focus()


func _criar_divididas() -> void:
	var tipo: String = ["task", "bug", "improvement"][_div_tipo.selected]
	var todos: Dictionary = _todos_por_id()
	for linha: String in _div_texto.text.split("\n", false):
		if linha.strip_edges() == "":
			continue
		var task: Dictionary = Store.new_item(_repo, tipo, _me, todos)
		todos[task.id] = task
		task.title = linha.strip_edges()
		task.group = _ideia_dividindo.title
		task.from_idea = _ideia_dividindo.id
		task.scope = _ideia_dividindo.get("scope", "macro")
		Store.save(_repo, task)
		_ideia_dividindo.promoted_to.append(task.id)
	_salvar(_ideia_dividindo)


## Tarefa aparece no quadro? (Internas só com o "Internal" ligado.)
func _visivel(t: Dictionary) -> bool:
	return _mostrar_internas or t.get("scope", "macro") != "internal"
