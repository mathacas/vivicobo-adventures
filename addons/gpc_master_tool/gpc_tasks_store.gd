@tool
extends RefCounted
## Dados do GPC Tasks. Cada task (ou bug, melhoria, ideia) é um arquivo JSON:
## - Macro: .gpc/tasks/<id>.json (sincroniza com o GitHub no branch "gpc-tasks", ver gpc_tasks_sync.gd);
## - Interno (equipe de IA): .gpc/internal/<id>.json (só neste computador).
## A pasta decide o escopo (campo "scope" só existe na memória, não no arquivo).
## A pasta começa com "." para o Godot ignorar (não aparece no FileSystem). O main NÃO
## guarda .gpc/ (está no .gitignore): o código e as tarefas andam separados.
##
## Automático pelo Git:
## - Commits do main com "[#id]" no texto movem a task para In progress; "[done #id]" para Done.
##   O GPC Git coloca essa marca sozinho quando você escolhe a task no Send.
## - "Quem está fazendo o quê" vem das tasks em andamento de cada um e dos últimos commits.
##
## As funções que chamam git bloqueiam: rode de dentro de uma Thread.

const G = preload("res://addons/gpc_master_tool/gpc_git.gd")

const DIR: String = ".gpc/tasks"
## Tarefas internas (equipe de IA): nunca sincronizam.
const DIR_INTERNO: String = ".gpc/internal"
## Estado local do sync (lista de apagadas). Nunca sincroniza.
const ARQUIVO_SYNC: String = ".gpc/sync.json"
const SCOPES: Array[String] = ["macro", "internal"]
const TYPES: Array[String] = ["task", "bug", "improvement", "idea", "question"]
## Prioridade (Mercadola): 1 = alta, 2 = média, 3 = baixa.
const PRIORITIES: Array[String] = ["1", "2", "3"]
## Equipe do Mercadola (os "chats"): sempre aparecem no dropdown de responsável, mesmo sem git.
const TEAM: Array[String] = ["mathacas"]  ## pessoas reais; quem fizer commit entra sozinho. IAs vão no campo "agent".
const STATUSES: Array[String] = ["backlog", "doing", "done"]
## Fields an old addon (format v1, no "fmt" seal) knows. Since format 2 every key of the item is saved
## (unknown ones too, so a newer addon's fields survive this one); see to_json.
## agent = chat de IA que fez/faz (vazio = gente). comments = [{id, author, agent?, at, text}].
## conflicts = versões que perderam num conflito de sync [{at, author, fields}].
const FIELDS: Array[String] = ["id", "title", "notes", "type", "status", "assignee", "group",
		"from_idea", "promoted_to", "created_by", "created_at", "updated_at", "updated_by", "shot",
		"scene", "priority", "agent", "comments", "conflicts"]
## Format seal written on every save: "fmt": 2 = written by an addon that keeps unknown keys and knows
## the v2 fields (test, decision). A file WITHOUT it was written by an old addon, which drops what it
## does not know: see rescue() (planos/ferramentas-gpc.md 1.2).
const FMT_KEY: String = "fmt"
const FMT: int = 2
## Keys that live only in memory (never saved). Keys starting with "_" are memory too.
const MEMORY_KEYS: Array[String] = ["scope", "commits"]
## Checklist marks in the notes ("- [ ] text"): open, ok, bug, fixed (test again).
const CHECK_MARKS: Array[String] = [" ", "x", "!", "~"]
## Screenshots of reports made in game (Ctrl+B): .gpc/tasks/shots/<id>.png (old ones: .jpg).
const SHOTS: String = "shots"
const SHOT_EXTS: Array[String] = ["png", "jpg"]
const ID_CHARS: String = "abcdefghjkmnpqrstuvwxyz23456789"
## Até quantos dias atrás os commits contam (para mover tasks e mostrar a equipe).
const DIAS_COMMITS: int = 90
const DIAS_EQUIPE: int = 14


# ---------- Arquivos locais (rápido, sem git) ----------

static func dir_path(repo: String) -> String:
	return repo.path_join(DIR)


static func internal_path(repo: String) -> String:
	return repo.path_join(DIR_INTERNO)


static func scope_path(repo: String, scope: String) -> String:
	return internal_path(repo) if scope == "internal" else dir_path(repo)


## Todas as tarefas (Macro e Internas). Cada uma ganha "scope" (pela pasta).
static func read_local(repo: String) -> Dictionary:
	var itens: Dictionary = {}
	for scope: String in SCOPES:
		var pasta: String = scope_path(repo, scope)
		if not DirAccess.dir_exists_absolute(pasta):
			continue
		for arquivo: String in DirAccess.get_files_at(pasta):
			if arquivo.get_extension() != "json":
				continue
			var item: Variant = parse(FileAccess.get_file_as_string(pasta.path_join(arquivo)))
			if item is Dictionary and not itens.has(item.id):  # Macro tem prioridade
				item.scope = scope
				itens[item.id] = item
	return itens


static func parse(texto: String) -> Variant:
	var dados: Variant = JSON.parse_string(texto)
	if not (dados is Dictionary) or not dados.has("id"):
		return null
	var item: Dictionary = dados
	item.id = str(item.id)
	for campo: String in ["title", "notes", "assignee", "group", "from_idea", "created_by", "shot", "scene", "agent", "updated_by"]:
		item[campo] = str(item.get(campo, ""))
	# Unknown type / status (a newer addon): shown as the default, the original goes back on save
	# while nobody changes the field (to_json).
	if not item.get("type", "") in TYPES:
		if item.has("type"):
			item._raw_type = item.type
		item.type = "task"
	if not item.get("status", "") in STATUSES:
		if item.has("status"):
			item._raw_status = item.status
		item.status = "backlog"
	item.priority = str(item.get("priority", "2"))
	if not item.priority in PRIORITIES:
		item.priority = "2"
	item.created_at = float(item.get("created_at", 0))
	item.updated_at = float(item.get("updated_at", 0))
	for lista: String in ["promoted_to", "comments", "conflicts"]:
		if not item.get(lista) is Array:
			item[lista] = []
	return item


## Texto do arquivo de uma tarefa: every key except the memory ones (MEMORY_KEYS and "_..."), so a
## field this addon does not know survives; whole numbers as ints; always with the seal "fmt": 2.
static func to_json(item: Dictionary) -> String:
	var limpo: Dictionary = {}
	for k: Variant in item.keys():
		var campo: String = str(k)
		if campo in MEMORY_KEYS or campo.begins_with("_"):
			continue
		if item[k] == null and not campo in FIELDS:
			continue  # an unknown field nobody has (merge of a side without it)
		limpo[campo] = _whole_ints(item[k])
	for campo: String in ["type", "status"]:
		var raw: Variant = item.get("_raw_" + campo)
		if raw != null and str(limpo.get(campo, "")) == ("task" if campo == "type" else "backlog"):
			limpo[campo] = raw  # nobody changed it: the original value goes back
	limpo[FMT_KEY] = FMT
	for campo: String in ["created_at", "updated_at"]:
		if limpo.has(campo):
			limpo[campo] = int(limpo[campo])
	# Listas vazias novas não entram (arquivo igual ao de antes para quem não usa).
	for campo: String in ["comments", "conflicts"]:
		if limpo.has(campo) and (limpo[campo] as Array).is_empty():
			limpo.erase(campo)
	for campo: String in ["agent", "updated_by"]:
		if limpo.has(campo) and str(limpo[campo]) == "":
			limpo.erase(campo)
	return JSON.stringify(limpo, "\t") + "\n"


## JSON reads every number as float: whole ones go back as ints (1, not 1.0), at any depth.
static func _whole_ints(v: Variant) -> Variant:
	if v is float and is_finite(v) and v == floorf(v) and absf(v) < 9.0e15:
		return int(v)
	if v is Array:
		return (v as Array).map(func(x: Variant) -> Variant: return _whole_ints(x))
	if v is Dictionary:
		var d: Dictionary = {}
		for k: Variant in v:
			d[k] = _whole_ints(v[k])
		return d
	return v


## Was this item written by an addon that knows format 2 (has the seal)?
static func has_seal(item: Dictionary) -> bool:
	return item.has(FMT_KEY)


## Is `campo` a saved field an old addon (v1) does not know? (test, decision, future ones)
static func is_new_field(campo: String) -> bool:
	return not campo in FIELDS and not campo in MEMORY_KEYS and not campo.begins_with("_") and campo != FMT_KEY


## Rescue on arrival (1.2 item 3): `incoming` came WITHOUT the seal (an old addon wrote it) over a
## `local` version WITH the seal. The old addon did not know the new fields, so their absence never
## means "deleted": they come back from `local`. Changes `incoming`; returns true when something came back.
static func rescue(incoming: Dictionary, local: Dictionary) -> bool:
	if has_seal(incoming) or not has_seal(local):
		return false
	var trouxe: bool = false
	for k: Variant in local:
		var campo: String = str(k)
		if is_new_field(campo) and not incoming.has(campo):
			incoming[campo] = local[k]
			trouxe = true
	return trouxe


# ---------- Writes by patch (same machine: panel, CLI) ----------

## Path of the task's file on disk ("" = none): Macro first, like read_local.
static func file_of(repo: String, id: String) -> String:
	for scope: String in SCOPES:
		var caminho: String = scope_path(repo, scope).path_join(id + ".json")
		if FileAccess.file_exists(caminho):
			return caminho
	return ""


## Re-reads the task from disk, applies only `changes` (null = remove the key) and saves. So an open
## panel never overwrites what the CLI wrote a moment ago. `agent` (not empty) = the AI chat that
## made the change (the task's "agent" field). Returns the saved item ({} = no such task).
static func patch(repo: String, id: String, changes: Dictionary, agent: String = "") -> Dictionary:
	var caminho: String = file_of(repo, id)
	if caminho == "":
		return {}
	var item: Variant = parse(FileAccess.get_file_as_string(caminho))
	if not item is Dictionary:
		return {}
	item.scope = "internal" if caminho.get_base_dir() == internal_path(repo) else "macro"
	for k: Variant in changes:
		if changes[k] == null:
			item.erase(k)
		else:
			item[k] = changes[k]
		# A field set on purpose wins over the original kept by parse.
		item.erase("_raw_" + str(k))
	if agent != "":
		item.agent = agent
	save(repo, item)
	return item


## Changes the mark of checklist line `line` (0-based line of the notes, "- [?] text") to `mark`
## (CHECK_MARKS). Checks the line's text first: if it is not `expect_text` any more (someone edited
## the notes), returns false and saves nothing.
## `extra` = other fields saved in the SAME write (e.g. the panel's bug mark also sets test.state).
static func set_check(repo: String, id: String, line: int, mark: String, expect_text: String, extra: Dictionary = {}) -> bool:
	if not mark in CHECK_MARKS:
		return false
	var caminho: String = file_of(repo, id)
	var item: Variant = parse(FileAccess.get_file_as_string(caminho)) if caminho != "" else null
	if not item is Dictionary:
		return false
	var linhas: PackedStringArray = str(item.notes).split("\n")
	if line < 0 or line >= linhas.size():
		return false
	var m: RegExMatch = RegEx.create_from_string("^(\\s*)- \\[( |x|!|~)\\] (.*)$").search(linhas[line])
	if m == null or m.get_string(3) != expect_text:
		return false
	linhas[line] = "%s- [%s] %s" % [m.get_string(1), mark, m.get_string(3)]
	var changes: Dictionary = extra.duplicate()
	changes.notes = "\n".join(linhas)
	return not patch(repo, id, changes).is_empty()


## The checklist of `notes`: one entry per "- [?] text" line, {line (0-based line of the notes),
## mark (CHECK_MARKS), text}. Other lines are skipped.
static func checklist(notes: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var re: RegEx = RegEx.create_from_string("^\\s*- \\[( |x|!|~)\\] (.*)$")
	var linhas: PackedStringArray = notes.split("\n")
	for i: int in linhas.size():
		var m: RegExMatch = re.search(linhas[i].trim_suffix("\r"))
		if m:
			out.append({"line": i, "mark": m.get_string(1), "text": m.get_string(2)})
	return out


## Checklist count: {total, done ("x"), bugs ("!"), fixed ("~")}.
static func checklist_count(notes: String) -> Dictionary:
	var c: Dictionary = {"total": 0, "done": 0, "bugs": 0, "fixed": 0}
	for e: Dictionary in checklist(notes):
		c.total += 1
		match str(e.mark):
			"x": c.done += 1
			"!": c.bugs += 1
			"~": c.fixed += 1
	return c


## The task waits for a test now (the derived "To test" column): test.state to_test / bug / fixed
## and not done.
static func is_to_test(item: Dictionary) -> bool:
	var t: Variant = item.get("test")
	return t is Dictionary and str(t.get("state", "")) in ["to_test", "bug", "fixed"] and item.get("status") != "done"


# ---------- The AI cursor (the CLI's "read": .gpc/internal/ai_cursor_<name>.json, never synced) ----------

static func cursor_path(repo: String, name: String) -> String:
	return internal_path(repo).path_join("ai_cursor_%s.json" % name.validate_filename())


## The saved cursor ({} = none yet). It has no "id", so read_local never takes it for a task.
static func read_cursor(repo: String, name: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(cursor_path(repo, name))) \
			if FileAccess.file_exists(cursor_path(repo, name)) else null
	return d.get("cards", {}) if d is Dictionary and d.get("cards") is Dictionary else {}


static func save_cursor(repo: String, name: String, cards: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(internal_path(repo))
	var f: FileAccess = FileAccess.open(cursor_path(repo, name), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"at": int(Time.get_unix_time_from_system()), "cards": cards}, "\t") + "\n")
		f.close()


## Grava a tarefa na pasta do escopo dela (item.scope: "macro" ou "internal").
## Trocar de escopo move o arquivo; sair do Macro conta como apagar do GitHub.
static func save(repo: String, item: Dictionary) -> void:
	var scope: String = str(item.get("scope", "macro"))
	if not scope in SCOPES:
		scope = "macro"
	item.updated_at = int(Time.get_unix_time_from_system())
	item.created_at = int(item.get("created_at", item.updated_at))
	item.updated_by = G.user_name(repo)
	var pasta: String = scope_path(repo, scope)
	DirAccess.make_dir_recursive_absolute(pasta)
	var arquivo: FileAccess = FileAccess.open(pasta.path_join(item.id + ".json"), FileAccess.WRITE)
	arquivo.store_string(to_json(item))
	arquivo.close()
	var outra: String = scope_path(repo, "macro" if scope == "internal" else "internal").path_join(item.id + ".json")
	if FileAccess.file_exists(outra):
		DirAccess.remove_absolute(outra)
		if scope == "internal":
			_marcar_apagada(repo, item.id)
	if scope == "macro":
		_desmarcar_apagada(repo, item.id)


static func delete(repo: String, id: String) -> void:
	var macro: String = dir_path(repo).path_join(id + ".json")
	if FileAccess.file_exists(macro):
		DirAccess.remove_absolute(macro)
		_marcar_apagada(repo, id)
	DirAccess.remove_absolute(internal_path(repo).path_join(id + ".json"))
	for e: String in SHOT_EXTS:
		var print_tela: String = shot_path(repo, id, e)
		if FileAccess.file_exists(print_tela):
			DirAccess.remove_absolute(print_tela)


## Id novo de comentário (4 letras), único dentro da tarefa.
static func new_comment(item: Dictionary, autor: String, texto: String, agente: String = "") -> Dictionary:
	var ids: Dictionary = {}
	for c: Variant in item.get("comments", []):
		if c is Dictionary:
			ids[str(c.get("id", ""))] = true
	var com: Dictionary = {"id": new_id(ids), "author": autor, "at": int(Time.get_unix_time_from_system()), "text": texto}
	if agente != "":
		com.agent = agente
	return com


# ---------- Apagadas (o sync só apaga do GitHub o que está nesta lista) ----------

static func deleted_ids(repo: String) -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(repo.path_join(ARQUIVO_SYNC))) \
			if FileAccess.file_exists(repo.path_join(ARQUIVO_SYNC)) else null
	if d is Dictionary and d.get("deleted") is Array:
		return (d.deleted as Array).map(func(x: Variant) -> String: return str(x))
	return []


static func set_deleted_ids(repo: String, ids: Array) -> void:
	DirAccess.make_dir_recursive_absolute(repo.path_join(ARQUIVO_SYNC).get_base_dir())
	var f: FileAccess = FileAccess.open(repo.path_join(ARQUIVO_SYNC), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"deleted": ids}, "\t") + "\n")
		f.close()


static func _marcar_apagada(repo: String, id: String) -> void:
	var ids: Array = deleted_ids(repo)
	if not id in ids:
		ids.append(id)
		set_deleted_ids(repo, ids)


static func _desmarcar_apagada(repo: String, id: String) -> void:
	var ids: Array = deleted_ids(repo)
	if id in ids:
		ids.erase(id)
		set_deleted_ids(repo, ids)


## Full path of a task's screenshot (may not exist). `ext` picks the file ("png" for new reports);
## empty = the one on disk (png first, then the old jpg), or the jpg path when there is none.
static func shot_path(repo: String, id: String, ext := "") -> String:
	var base: String = dir_path(repo).path_join(SHOTS).path_join(id)
	if ext != "":
		return base + "." + ext
	for e: String in SHOT_EXTS:
		if FileAccess.file_exists(base + "." + e):
			return base + "." + e
	return base + ".jpg"


static func new_item(repo: String, type: String, me: String, existentes: Dictionary) -> Dictionary:
	var agora: int = int(Time.get_unix_time_from_system())
	return {
		"id": new_id(existentes), "title": "", "notes": "", "type": type, "status": "backlog",
		"assignee": "", "group": "", "from_idea": "", "promoted_to": [], "priority": "2",
		"created_by": me, "created_at": agora, "updated_at": agora, "scope": "macro",
		"agent": "", "comments": [], "conflicts": [],
	}


## Id curto (4 letras/números) para usar no commit: [#k7q2].
static func new_id(existentes: Dictionary) -> String:
	while true:
		var id: String = ""
		for i: int in 4:
			id += ID_CHARS[randi() % ID_CHARS.length()]
		if not existentes.has(id):
			return id
	return ""


# ---------- Quadro completo (usa git: rode numa thread) ----------

## Junta: as tasks deste computador (o sync já trouxe as do outro) + commits que movem tasks.
## Devolve {items, team, me, people, remote, offline, git}. "pending" quem preenche é o painel
## (gpc_tasks_sync.gd), para este arquivo não depender do sync.
## fetch = também busca os commits do main no GitHub (sem janela de login).
static func load_board(repo: String, fetch: bool) -> Dictionary:
	if not has_git(repo):
		return load_board_local(repo)
	var resultado: Dictionary = {"items": [], "team": [], "pending": 0, "remote": false, "offline": false, "git": true}
	if fetch:
		resultado.offline = G.run(repo, ["-c", "credential.interactive=never", "-c", "core.askPass=",
				"fetch", "--quiet"]).code != 0
	var eu: String = G.user_name(repo)
	resultado.me = eu
	var itens: Dictionary = read_local(repo)
	var tem_remoto: bool = G.has_upstream(repo)
	resultado.remote = tem_remoto

	# Commits: movem tasks e mostram quem está fazendo o quê.
	var refs: Array = ["HEAD"]
	if tem_remoto:
		refs.append("@{u}")
	# %aN e %aE já vêm corrigidos pelo .mailmap (um nome e um e-mail por pessoa).
	var log: String = G.out(repo, ["log"] + refs + ["--since=%d.days" % DIAS_COMMITS, "--format=%h%x1f%aN%x1f%at%x1f%aE%x1f%s"])
	var commits: Array = []
	var emails: Dictionary = {}  ## nome -> e-mail (para a foto)
	for linha: String in log.split("\n", false):
		var p: PackedStringArray = linha.split(char(0x1f))
		if p.size() >= 5:
			commits.append({"hash": p[0], "author": p[1], "at": p[2].to_float(), "msg": p[4]})
			if not emails.has(p[1]):
				emails[p[1]] = p[3].strip_edges().to_lower()
	commits.reverse()  # do mais antigo para o mais novo
	var marca: RegEx = RegEx.create_from_string("\\[(done\\s+)?#([a-z0-9]{4})\\]")
	for item: Dictionary in itens.values():
		item.commits = []
	var equipe: Dictionary = {}
	var limite_equipe: float = Time.get_unix_time_from_system() - DIAS_EQUIPE * 86400
	for c: Dictionary in commits:
		for m: RegExMatch in marca.search_all(c.msg):
			var item: Dictionary = itens.get(m.get_string(2), {})
			if item.is_empty():
				continue
			item.commits.append(c)
			# Só vale se o commit for mais novo que a última mudança feita na mão.
			if c.at > item.updated_at:
				if m.get_string(1) != "":
					item.status = "done"
				elif item.status == "backlog":
					item.status = "doing"
				if item.assignee == "":
					item.assignee = c.author
		# Commits automáticos do quadro não contam como "o que a pessoa fez".
		if c.at >= limite_equipe and not c.msg.begins_with("Tasks:"):
			equipe[c.author] = {"name": c.author, "last_at": c.at, "last_msg": c.msg, "doing": []}

	# Equipe: quem commitou nos últimos dias + quem tem task em andamento.
	if not equipe.has(eu):
		equipe[eu] = {"name": eu, "last_at": 0.0, "last_msg": "", "doing": []}
	for item: Dictionary in itens.values():
		if item.type != "idea" and item.status == "doing" and item.assignee != "":
			if not equipe.has(item.assignee):
				equipe[item.assignee] = {"name": item.assignee, "last_at": 0.0, "last_msg": "", "doing": []}
			equipe[item.assignee].doing.append(item)
	var pessoas: Array = equipe.values()
	pessoas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.last_at > b.last_at)
	resultado.team = pessoas
	resultado.items = itens.values()

	# Todo mundo que dá para escolher como responsável: quem já fez commit (qualquer época),
	# quem aparece em alguma task e você. Com o e-mail, para a foto do GitHub.
	for linha: String in G.out(repo, ["log"] + refs + ["--format=%aN%x1f%aE"]).split("\n", false):
		var p: PackedStringArray = linha.split(char(0x1f))
		if p.size() >= 2 and not emails.has(p[0]):
			emails[p[0]] = p[1].strip_edges().to_lower()
	if not emails.has(eu):
		emails[eu] = my_email(repo)
	for item: Dictionary in itens.values():
		for nome: String in [item.assignee, item.created_by]:
			if nome != "" and not emails.has(nome):
				emails[nome] = ""
	for nome: String in TEAM:
		if not emails.has(nome):
			emails[nome] = ""
	var nomes: Array = emails.keys()
	nomes.sort_custom(func(a: String, b: String) -> bool:
		if (a == eu) != (b == eu):
			return a == eu  # você primeiro
		return a.naturalnocasecmp_to(b) < 0)
	var lista: Array = []
	for nome: String in nomes:
		lista.append({"name": nome, "email": emails[nome]})
	resultado.people = lista
	for p: Dictionary in pessoas:
		p.email = emails.get(p.name, "")
	return resultado


## O projeto tem git? (pasta .git na raiz). Sem git, nada de rodar comandos git.
static func has_git(repo: String) -> bool:
	return DirAccess.dir_exists_absolute(repo.path_join(".git"))


## Quadro sem git (Mercadola hoje): só os arquivos locais; equipe = quem tem task em andamento.
static func load_board_local(repo: String) -> Dictionary:
	var itens: Dictionary = read_local(repo)
	var equipe: Dictionary = {}
	for item: Dictionary in itens.values():
		item.commits = []
		if item.type != "idea" and item.status == "doing" and item.assignee != "":
			if not equipe.has(item.assignee):
				equipe[item.assignee] = {"name": item.assignee, "last_at": 0.0, "last_msg": "", "doing": [], "email": ""}
			equipe[item.assignee].doing.append(item)
	var pessoas: Array = []
	for nome: String in TEAM:
		pessoas.append({"name": nome, "email": ""})
	for item: Dictionary in itens.values():
		for nome: String in [item.assignee, item.created_by]:
			if nome != "" and not nome in TEAM and not pessoas.any(func(p: Dictionary) -> bool: return p.name == nome):
				pessoas.append({"name": nome, "email": ""})
	return {"items": itens.values(), "team": equipe.values(), "people": pessoas,
			"pending": 0, "remote": false, "offline": false, "git": false, "me": G.user_name(repo)}


## Seu e-mail como aparece nos commits (corrigido pelo .mailmap).
static func my_email(repo: String) -> String:
	var nome: String = G.out(repo, ["config", "user.name"])
	var email: String = G.out(repo, ["config", "user.email"])
	if email == "":
		return ""
	var mapeado: String = G.out(repo, ["check-mailmap", "%s <%s>" % [nome, email]])
	var ini: int = mapeado.find("<")
	var fim: int = mapeado.find(">", ini)
	if ini >= 0 and fim > ini:
		return mapeado.substr(ini + 1, fim - ini - 1).strip_edges().to_lower()
	return email.strip_edges().to_lower()


## Tasks com mudança local ainda não compartilhada (novas, editadas ou apagadas).
## id -> [caminhos] (o .json e, se tiver, o print de tela em shots/).
## O Share manda as tasks sem mexer no seu commit (HEAD), então depois dele os arquivos
## continuam "mudados" em relação ao HEAD, mas iguais ao GitHub: esses não contam.
static func pending_ids(repo: String) -> Dictionary:
	var ids: Dictionary = {}
	var mudados: Array[String] = _caminhos_mudados(repo)
	var iguais: Dictionary = _iguais_ao_github(repo, mudados)
	for caminho: String in mudados:
		if iguais.has(caminho):
			continue
		var id: String = caminho.get_file().get_basename()
		if not ids.has(id):
			ids[id] = []
		ids[id].append(caminho)
	return ids


## Arquivos do quadro mudados em relação ao seu commit (HEAD).
static func _caminhos_mudados(repo: String) -> Array[String]:
	var caminhos: Array[String] = []
	for par: Array in G.status_lines(repo, ["--", DIR]):
		caminhos.append(par[1])
	return caminhos


## Dos caminhos dados, quais estão iguais à versão do GitHub (@{u}): mesmo conteúdo, ou
## apagado aqui e lá. Devolve um Dictionary usado como conjunto.
static func _iguais_ao_github(repo: String, caminhos: Array[String]) -> Dictionary:
	var iguais: Dictionary = {}
	if caminhos.is_empty() or not G.has_upstream(repo):
		return iguais
	# Hash de cada arquivo na versão do GitHub (quem não está na lista não existe lá).
	var remoto: Dictionary = {}
	for linha: String in G.out(repo, ["ls-tree", "@{u}", "--"] + caminhos).split("\n", false):
		var partes: PackedStringArray = linha.split("\t")
		if partes.size() == 2:
			remoto[partes[1]] = partes[0].split(" ")[-1]
	# Hash do seu arquivo, do mesmo jeito que o git guardaria (com os mesmos filtros).
	var existentes: Array[String] = []
	for caminho: String in caminhos:
		if FileAccess.file_exists(repo.path_join(caminho)):
			existentes.append(caminho)
		elif not remoto.has(caminho):
			iguais[caminho] = true  # apagado aqui e lá
	if not existentes.is_empty():
		var hashes: PackedStringArray = G.out(repo, ["hash-object", "--"] + existentes).split("\n", false)
		for i: int in mini(hashes.size(), existentes.size()):
			if remoto.get(existentes[i], "") == hashes[i].strip_edges():
				iguais[existentes[i]] = true
	return iguais


## Antes de um pull: as tasks que você já compartilhou estão iguais às do GitHub, mas
## o git não sabe disso e recusaria o pull ("seriam sobrescritas"). Volta esses arquivos
## para o seu commit (ou apaga, se são novos); o pull traz a mesma versão de volta.
## Só mexe em arquivo de task igual ao GitHub: nada se perde.
static func prepare_for_pull(repo: String) -> void:
	var caminhos: Array[String] = _caminhos_mudados(repo)
	var iguais: Dictionary = _iguais_ao_github(repo, caminhos)
	if iguais.is_empty():
		return
	var no_head: Dictionary = {}
	for linha: String in G.out(repo, ["ls-tree", "-r", "--name-only", "HEAD", "--", DIR]).split("\n", false):
		no_head[linha.strip_edges()] = true
	var voltar: Array[String] = []
	for caminho: String in iguais:
		if no_head.has(caminho):
			voltar.append(caminho)
		elif FileAccess.file_exists(repo.path_join(caminho)):
			DirAccess.remove_absolute(repo.path_join(caminho))
	if not voltar.is_empty():
		G.run(repo, ["checkout", "HEAD", "--"] + voltar)
