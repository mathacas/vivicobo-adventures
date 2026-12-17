@tool
extends RefCounted
## Roda comandos git na pasta do projeto. Usado por todas as ferramentas GPC.
## Bloqueia até o git terminar: chame de dentro de uma Thread.


## Trava compartilhada pelos dois painéis (GPC Git e GPC Tasks): só um trabalho de git do
## plugin roda por vez. Antes, as threads dos dois painéis rodavam ao mesmo tempo (ex.:
## depois de um Send, o Tasks recarrega e o Git conta os arquivos) e o editor às vezes
## fechava sozinho (crash). A trava do Godot é reentrante: a mesma thread pode pegá-la
## de novo (um trabalho chama vários comandos) sem travar a si mesma.
## (Mercadola) Sem "static var": no Godot 4 um script com static var fica preso até o fim
## e o editor acusava "ObjectDB instances leaked / resources still in use" ao fechar.
## A trava e o nome ficam guardados no Engine (meta) e o plugin solta tudo no _exit_tree.
const META_TRAVA: StringName = &"master_tool_gpc_trava"
const META_NOME: StringName = &"master_tool_gpc_nome"
## Quanto um trabalho espera a vez antes de rodar mesmo assim (nunca trava o editor de vez).
const ESPERA_MAXIMA_MS: int = 120000


static func run(repo: String, args: Array) -> Dictionary:
	var full: PackedStringArray = PackedStringArray(["-C", repo])
	for a: Variant in args:
		full.append(_escapar_windows(str(a)))
	var output: Array = []
	# Guarda a trava numa variável local: se o Godot recarregar este script no meio,
	# _trava vira outra e a thread soltaria uma trava que nunca pegou.
	var trava: Mutex = a_trava()
	trava.lock()
	var code: int = OS.execute("git", full, output, true)
	trava.unlock()
	return {"code": code, "out": _corrigir_acentos("\n".join(PackedStringArray(output)))}


## Roda um trabalho inteiro (de dentro de uma Thread) segurando a trava, para os dois
## painéis nunca rodarem git ao mesmo tempo. Use: thread.start(G.com_trava.bind(job)).
static func com_trava(job: Callable) -> void:
	var trava: Mutex = a_trava()  # local: mesmo motivo do run()
	var travou: bool = trava.try_lock()
	var esperou: int = 0
	while not travou and esperou < ESPERA_MAXIMA_MS:
		OS.delay_msec(20)
		esperou += 20
		travou = trava.try_lock()
	job.call()
	if travou:
		trava.unlock()


## No Windows o Godot põe aspas em volta do argumento que tem espaço, mas não protege as
## aspas de DENTRO dele. Uma mensagem de commit com aspas ("assim") era cortada ali e o
## resto virava nome de arquivo ("pathspec ... did not match"), e o Send falhava.
## Aqui protege do jeito que o Windows lê: \" para a aspa, e as barras invertidas logo
## antes de uma aspa (ou do fim, quando o Godot vai fechar aspas) são dobradas.
static func _escapar_windows(arg: String) -> String:
	if OS.get_name() != "Windows" or not ("\"" in arg or "\\" in arg):
		return arg
	var vai_ter_aspas: bool = " " in arg or "\t" in arg or "\n" in arg or arg.is_empty()
	var resultado: String = ""
	var barras: int = 0
	for i: int in arg.length():
		var c: String = arg[i]
		if c == "\\":
			barras += 1
		elif c == "\"":
			resultado += "\\".repeat(barras * 2 + 1) + "\""
			barras = 0
		else:
			resultado += "\\".repeat(barras) + c
			barras = 0
	resultado += "\\".repeat(barras * 2 if vai_ter_aspas else barras)
	return resultado


## No Windows o Godot lê a saída do git byte a byte ("JoÃ£o"), mas o git manda UTF-8.
## Junta os bytes de novo e lê como UTF-8 ("João").
static func _corrigir_acentos(texto: String) -> String:
	if OS.get_name() != "Windows" or texto.is_empty():
		return texto
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(texto.length())
	var tem_acento: bool = false
	for i: int in texto.length():
		var c: int = texto.unicode_at(i)
		if c > 255:
			return texto  # já veio certo
		tem_acento = tem_acento or c > 127
		bytes[i] = c
	if not tem_acento:
		return texto
	var certo: String = bytes.get_string_from_utf8()
	return texto if certo.is_empty() or "�" in certo else certo


static func out(repo: String, args: Array) -> String:
	return run(repo, args).out.strip_edges()


## Script that commits only the configs the human saved (the list of paths: tools/git/config_paths.txt).
const SEND_CONFIGS_SCRIPT: String = "tools/gpc/git/send_configs.sh"


## Runs tools/gpc/git/send_configs.sh with args (e.g. ["--dry-run"]) holding the git lock.
## Returns {code, out, count, files}: count = N from the last line "CONFIGS: N ...", -1 if missing;
## files = the paths the script listed (repo-relative).
static func send_configs(repo: String, args: Array) -> Dictionary:
	var bash: String = bash_path(repo)
	if bash.is_empty():
		return {"code": -1, "out": "ERROR: bash not found (Git for Windows ships it).", "count": -1}
	var full: PackedStringArray = PackedStringArray([repo.path_join(SEND_CONFIGS_SCRIPT)])
	full.append_array(PackedStringArray(args))
	var output: Array = []
	var trava: Mutex = a_trava()
	trava.lock()
	var code: int = OS.execute(bash, full, output, true)
	trava.unlock()
	var raw: String = _corrigir_acentos("\n".join(PackedStringArray(output)))
	var text: String = raw.strip_edges()
	var count: int = -1
	var files: PackedStringArray = []
	for line: String in raw.split("\n"):  # raw: the strip would eat the first file's indent
		line = line.trim_suffix("\r")
		if line.begins_with("CONFIGS: "):
			count = line.trim_prefix("CONFIGS: ").get_slice(" ", 0).to_int()
		elif line.begins_with("  ") and not line.strip_edges().is_empty():
			files.append(line.strip_edges())  # the script lists each file as "  path"
	return {"code": code, "out": text, "count": count, "files": files}


## The config pathspecs of the project (GPC_CONFIG_PATHS or tools/git/config_paths.txt; the same
## list send_configs.sh reads). Empty when the project has no list.
static func config_pathspecs(repo: String) -> PackedStringArray:
	var lista: String = OS.get_environment("GPC_CONFIG_PATHS")
	if lista == "":
		lista = "tools/git/config_paths.txt"
	var caminho: String = repo.path_join(lista) if lista.is_relative_path() else lista
	var specs: PackedStringArray = []
	if not FileAccess.file_exists(caminho):
		return specs
	for linha: String in FileAccess.get_file_as_string(caminho).split("\n", false):
		linha = linha.strip_edges()
		if linha != "" and not linha.begins_with("#"):
			specs.append(linha)
	return specs


## bash to run the repo scripts. On Windows it is Git's own bash (found from git --exec-path),
## never the bash.exe in System32 (that one is WSL).
static func bash_path(repo: String) -> String:
	if OS.get_name() != "Windows":
		return "bash"
	var dir: String = out(repo, ["--exec-path"]).replace("\\", "/")
	while not dir.is_empty():
		if FileAccess.file_exists(dir.path_join("bin/bash.exe")):
			return dir.path_join("bin/bash.exe")
		var parent: String = dir.get_base_dir()
		if parent == dir:
			break
		dir = parent
	return ""


## Linhas do "git status --porcelain" como [código de 2 letras, caminho].
## (Não usar out() aqui: o strip comeria o espaço do começo de " M arquivo".)
static func status_lines(repo: String, args: Array = []) -> Array:
	var linhas: Array = []
	for linha: String in run(repo, ["status", "--porcelain", "--untracked-files=all"] + args).out.split("\n", false):
		linha = linha.trim_suffix("\r")
		if linha.length() < 4:
			continue
		var caminho: String = linha.substr(3).strip_edges().trim_prefix("\"").trim_suffix("\"")
		if " -> " in caminho:
			caminho = caminho.split(" -> ")[1]
		linhas.append([linha.substr(0, 2), caminho])
	return linhas


## Seu nome como aparece na equipe: o user.name do git, corrigido pelo .mailmap
## (assim "mathacas" e "Matheus Fetzner" viram a mesma pessoa).
static func user_name(repo: String) -> String:
	var guardado: String = str(Engine.get_meta(META_NOME, ""))
	if guardado != "":
		return guardado
	var nome: String = out(repo, ["config", "user.name"])
	var email: String = out(repo, ["config", "user.email"])
	if email != "":
		var mapeado: String = out(repo, ["check-mailmap", "%s <%s>" % [nome, email]])
		var fim: int = mapeado.find(" <")
		if fim > 0:
			nome = mapeado.substr(0, fim)
	nome = nome if nome != "" else "someone"
	Engine.set_meta(META_NOME, nome)
	return nome


static func has_upstream(repo: String) -> bool:
	return run(repo, ["rev-parse", "--abbrev-ref", "@{u}"]).code == 0


## Arquivos em conflito agora (merge parado no meio).
static func conflicted_files(repo: String) -> String:
	# O OS.execute junta a saída de erro: no Windows vinham avisos ("warning: in the working
	# copy of ..., LF will be replaced by CRLF") que pareciam arquivos em conflito.
	var arquivos: PackedStringArray = PackedStringArray()
	for linha: String in out(repo, ["diff", "--name-only", "--diff-filter=U"]).split("\n", false):
		linha = linha.strip_edges()
		if linha != "" and not linha.begins_with("warning:") and not linha.begins_with("hint:"):
			arquivos.append(linha)
	return "\n".join(arquivos)


## A trava compartilhada (cria na primeira vez).
static func a_trava() -> Mutex:
	if not Engine.has_meta(META_TRAVA):
		Engine.set_meta(META_TRAVA, Mutex.new())
	return Engine.get_meta(META_TRAVA) as Mutex


## Plugin abrindo: cria a trava antes de qualquer thread.
static func preparar() -> void:
	a_trava()


## Plugin fechando (depois que as threads dos painéis terminaram): solta tudo que é static,
## para o Godot não acusar vazamento ao fechar o editor.
static func liberar() -> void:
	if Engine.has_meta(META_TRAVA):
		Engine.remove_meta(META_TRAVA)
	if Engine.has_meta(META_NOME):
		Engine.remove_meta(META_NOME)
