@tool
extends EditorPlugin
## GPC Master Tool: ferramentas da equipe dentro do editor do Godot.
## Cada ferramenta é uma aba (EditorDock) com a cor dela; o visual é o mesmo (gpc_style.gd).
##
## Versão Mercadola (trazida do balat-ro):
## - O projeto ainda NÃO usa git. Sem a pasta .git, a aba "GPC Git" nem aparece e o
##   "GPC Tasks" funciona só com os arquivos locais (.gpc/tasks/*.json).
##   Quando o projeto ganhar git, as duas abas passam a funcionar como no balat-ro.
## - Ctrl+B in game: the Debug Kit (addons/gpc_debug_kit/) captures and opens the dialog; gpc_bug.gd
##   (autoload GpcBug) is only its sink and writes the task (docs/arquitetura.md, rule 68).

const S = preload("res://addons/gpc_master_tool/gpc_style.gd")
const TasksDock: GDScript = preload("res://addons/gpc_master_tool/gpc_tasks_dock.gd")
const G = preload("res://addons/gpc_master_tool/gpc_git.gd")
const CAMINHO_GIT_DOCK: String = "res://addons/gpc_master_tool/gpc_dock.gd"

const USAR_CTRL_B: bool = true
const AUTOLOAD_BUG: String = "GpcBug"
const CAMINHO_BUG: String = "res://addons/gpc_master_tool/gpc_bug.gd"

var _docks: Array[EditorDock] = []


static func tem_git() -> bool:
	return DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://").path_join(".git"))


func _enter_tree() -> void:
	G.preparar()
	var tasks: Control = TasksDock.new()
	_adicionar("GPC Tasks", "master_tool_gpc_tasks", S.TAB_TASKS, tasks)
	if tem_git():
		var git: Control = (load(CAMINHO_GIT_DOCK) as GDScript).new()
		_adicionar("GPC Git", "master_tool_gpc_git", S.TAB_GIT, git)
		# Um avisa o outro: puxou/mandou no Git -> o quadro relê; compartilhou o quadro -> o Git confere.
		git.repo_changed.connect(tasks.refresh.bind(false))
		tasks.board_shared.connect(git._conferir.bind(true))
	if USAR_CTRL_B and not ProjectSettings.has_setting("autoload/" + AUTOLOAD_BUG):
		add_autoload_singleton(AUTOLOAD_BUG, CAMINHO_BUG)


## Desligou o plugin: tira o autoload do Ctrl+B também (se tiver).
func _disable_plugin() -> void:
	if ProjectSettings.has_setting("autoload/" + AUTOLOAD_BUG):
		remove_autoload_singleton(AUTOLOAD_BUG)


func _adicionar(titulo: String, chave: String, cor: Color, conteudo: Control) -> void:
	var dock: EditorDock = EditorDock.new()
	dock.title = titulo
	dock.title_color = cor
	dock.layout_key = chave
	dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_UL
	dock.add_child(conteudo)
	add_dock(dock)
	_docks.append(dock)


func _exit_tree() -> void:
	for dock: EditorDock in _docks:
		remove_dock(dock)
		dock.queue_free()
	_docks.clear()
	# As threads dos painéis já terminaram (cada painel espera a sua no _exit_tree).
	G.liberar()
