extends SceneTree
## GPC Tasks for the AI chats (planos/ferramentas-gpc.md 1.3): one command, only what changed.
##   bash tools/gpc/gpc_tasks.sh <command>     (runs this headless: -s res://addons/gpc_master_tool/gpc_tasks_cli.gd -- <command>)
## Commands:
##   read [--peek] [--all] [--as <name>]   what changed since the cursor (.gpc/internal/ai_cursor_<name>.json)
##   batch <file.json>                     the night batch: cards to test, new cards, decisions
##   fixed <id> "<note>" [--agent <name>]  test = fixed, [!] -> [~], AI comment
##   comment <id> "<text>" [--agent <name>]
## Option on every command: --repo <path> (default: this project). Reads and writes the local files
## only (no git, no network); every write goes through the store (Store.save / Store.patch).
## Output in English, one line per change. Exit code: 0 ok, 1 bad command or missing card.

const Store = preload("res://addons/gpc_master_tool/gpc_tasks_store.gd")
const G = preload("res://addons/gpc_master_tool/gpc_git.gd")

const DEFAULT_READER: String = "vivicobo"
const DEFAULT_AGENT: String = "vivicobo"


func _initialize() -> void:
	var r: Dictionary = run(ProjectSettings.globalize_path("res://").trim_suffix("/"), OS.get_cmdline_user_args())
	for line: String in r.lines:
		print(line)
	quit(int(r.code))


## Runs one command. Returns {code, lines}. `args` = the words after "--".
static func run(repo: String, args: PackedStringArray) -> Dictionary:
	var a: Array = Array(args)
	var i: int = a.find("--repo")
	if i >= 0 and i + 1 < a.size():
		repo = str(a[i + 1]).trim_suffix("/")
		a.remove_at(i + 1)
		a.remove_at(i)
	if a.is_empty():
		return _usage()
	var cmd: String = str(a.pop_front())
	var reader: String = _opt(a, "--as", DEFAULT_READER)
	var agent: String = _opt(a, "--agent", DEFAULT_AGENT)
	var peek: bool = a.has("--peek")
	var all: bool = a.has("--all")
	a = a.filter(func(w: Variant) -> bool: return not str(w) in ["--peek", "--all"])
	match cmd:
		"read":
			return read(repo, peek, all, reader)
		"batch":
			return batch(repo, str(a[0])) if a.size() > 0 else _usage()
		"fixed":
			return fixed(repo, str(a[0]), str(a[1]), agent) if a.size() >= 2 else _usage()
		"comment":
			return comment(repo, str(a[0]), str(a[1]), agent) if a.size() >= 2 else _usage()
	return _usage()


# ---------- read ----------

## What the human did since the last read: test states, decision answers, checklist marks,
## comments by people, cards made by people, new conflicts. `peek` = don't save the cursor;
## `all` = everything waiting now (ignores the cursor).
static func read(repo: String, peek: bool, all: bool, reader: String) -> Dictionary:
	var items: Dictionary = Store.read_local(repo)
	var cursor: Dictionary = Store.read_cursor(repo, reader)
	var first: bool = not FileAccess.file_exists(Store.cursor_path(repo, reader))
	var lines: PackedStringArray = []
	var n: int = 0
	var ids: Array = items.keys()
	ids.sort()
	var novo: Dictionary = {}
	for id: String in ids:
		var item: Dictionary = items[id]
		var snap: Dictionary = snapshot(item)
		novo[id] = snap
		var bloco: PackedStringArray = waiting_lines(item) if all or first else changed_lines(item, cursor.get(id, {}), snap, cursor.has(id))
		if not bloco.is_empty():
			n += 1
			lines.append_array(bloco)
	if all or first:
		lines.append("%d waiting." % n if n > 0 else "Nothing waiting.")
	else:
		lines.append("%d change(s)." % n if n > 0 else "No changes.")
	if peek:
		lines[lines.size() - 1] += " Cursor not saved (peek)."
	else:
		Store.save_cursor(repo, reader, novo)
		lines[lines.size() - 1] += " Cursor created." if first else " Cursor saved."
	return {"code": 0, "lines": lines}


## The card as the cursor keeps it: {t test state, d decision answer, c checklist marks, n human
## comment ids, s status, k conflict count}.
static func snapshot(item: Dictionary) -> Dictionary:
	var marks: String = ""
	for e: Dictionary in Store.checklist(str(item.get("notes", ""))):
		marks += str(e.mark)
	var humanos: Array = []
	for c: Variant in item.get("comments", []):
		if c is Dictionary and str(c.get("agent", "")) == "":
			humanos.append(str(c.get("id", "")))
	var t: Variant = item.get("test")
	var d: Variant = item.get("decision")
	return {"t": str(t.get("state", "")) if t is Dictionary else "",
			"d": str(d.get("answer", "")) if d is Dictionary else "",
			"c": marks, "n": humanos, "s": str(item.get("status", "")),
			"k": (item.get("conflicts", []) as Array).size()}


## Lines of a card that changed since `old` (`known` = the card was in the cursor).
static func changed_lines(item: Dictionary, old: Dictionary, snap: Dictionary, known: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	var id: String = str(item.id)
	if not known:
		if str(item.get("agent", "")) == "":  # A card made by people (Ctrl+B, idea): the AI made the others.
			out.append("new #%s %s by %s \"%s\"%s" % [id, item.get("type", "task"), _who(item), item.get("title", ""),
					" (Ctrl+B)" if str(item.get("shot", "")) != "" else ""])
		return out
	# Only what PEOPLE do: they set ok / bug and mark x / !; the AI's own to_test, fixed and [~]
	# (batch, fixed) never come back to it.
	var old_c: String = str(old.get("c", ""))
	var marcou: bool = snap.c.count("x") != old_c.count("x") or snap.c.count("!") > old_c.count("!")
	if snap.t != str(old.get("t", "")) and snap.t in ["ok", "bug"]:
		out.append(_test_line(item, str(old.get("t", ""))))
	elif marcou and snap.t != "":
		out.append(_test_line(item, ""))
	elif marcou:
		out.append("#%s checks %s \"%s\"" % [id, _checks(item), item.get("title", "")])
	if snap.d != str(old.get("d", "")):
		out.append("#%s decision %s \"%s\"" % [id, snap.d if snap.d != "" else "reopened", item.get("title", "")])
	var vistos: Array = old.get("n", [])
	var novos: PackedStringArray = []
	for c: Variant in item.get("comments", []):
		if c is Dictionary and str(c.get("agent", "")) == "" and not vistos.has(str(c.get("id", ""))):
			novos.append("  %s: \"%s\"" % [c.get("author", "?"), str(c.get("text", "")).replace("\n", " ")])
	if not novos.is_empty():
		if out.is_empty():
			out.append("#%s comment \"%s\"" % [id, item.get("title", "")])
		out.append_array(novos)
	if int(snap.k) > int(old.get("k", 0)):
		out.append("#%s conflict \"%s\" (open the card in GPC Tasks)" % [id, item.get("title", "")])
	return out


## Lines of a card that waits for someone now (--all): a test not done, an open decision.
static func waiting_lines(item: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	if Store.is_to_test(item):
		out.append(_test_line(item, ""))
	var d: Variant = item.get("decision")
	if d is Dictionary and item.get("status") != "done":
		var ans: String = str(d.get("answer", ""))
		out.append("#%s decision %s \"%s\"" % [item.id, ans if ans != "" else "open", item.get("title", "")])
	return out


static func _test_line(item: Dictionary, was: String) -> String:
	var t: Dictionary = item.get("test", {})
	var line: String = "#%s test %s" % [item.id, t.get("state", "")]
	if was != "":
		line += " (was %s)" % was
	line += " \"%s\"" % item.get("title", "")
	var checks: String = _checks(item)
	if checks != "":
		line += " checks " + checks
	if str(item.get("scene", "")) != "":
		line += " " + str(item.scene)
	return line


static func _checks(item: Dictionary) -> String:
	var c: Dictionary = Store.checklist_count(str(item.get("notes", "")))
	if int(c.total) == 0:
		return ""
	var s: String = "%d/%d" % [c.done, c.total]
	if int(c.bugs) > 0:
		s += " !%d" % c.bugs
	return s


static func _who(item: Dictionary) -> String:
	var who: String = str(item.get("created_by", ""))
	return who if who != "" else "?"


# ---------- batch ----------

## The night batch: {"batch": "2026-11-16", "agent": "vivicobo", "items": [{id | title, type?,
## scene?, checks?: [..], decision?: "yes_no" | "do_skip", notes?}]}.
static func batch(repo: String, path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not d is Dictionary or not d.get("items") is Array:
		return {"code": 1, "lines": PackedStringArray(["ERROR: can't read the batch %s (needs {batch, agent, items: [...]})" % path])}
	var nome: String = str(d.get("batch", Time.get_date_string_from_system()))
	var agent: String = str(d.get("agent", DEFAULT_AGENT))
	var agora: int = int(Time.get_unix_time_from_system())
	var lines: PackedStringArray = []
	var code: int = 0
	for e: Variant in d.items:
		if not e is Dictionary:
			continue
		var entry: Dictionary = e
		var checks: Array = entry.get("checks", [])
		if entry.has("id"):
			var id: String = str(entry.id)
			var path_id: String = Store.file_of(repo, id)
			var item: Variant = Store.parse(FileAccess.get_file_as_string(path_id)) if path_id != "" else null
			if not item is Dictionary:
				lines.append("ERROR: no card #%s" % id)
				code = 1
				continue
			var changes: Dictionary = {"status": "doing"}
			var notes: String = _add_checks(str(item.notes), checks)
			if notes != str(item.notes):
				changes.notes = notes
			if entry.has("scene"):
				changes.scene = str(entry.scene)
			if entry.has("decision"):
				changes.decision = _decision(str(entry.decision), agent, agora)
			else:
				var old: Variant = item.get("test")
				var rodada: int = int(old.get("round", 0)) + 1 if old is Dictionary else 1
				changes.test = {"state": "to_test", "batch": nome, "round": rodada, "at": agora, "by": agent}
			var salvo: Dictionary = Store.patch(repo, id, changes, agent)
			lines.append(_batch_line(salvo, false, entry.has("decision")))
			continue
		var existentes: Dictionary = Store.read_local(repo)
		var tem_decisao: bool = entry.has("decision")
		var novo: Dictionary = Store.new_item(repo, str(entry.get("type", "question" if tem_decisao else "task")),
				G.user_name(repo), existentes)
		novo.title = str(entry.get("title", ""))
		novo.notes = _add_checks(str(entry.get("notes", "")), checks)
		novo.status = "doing"
		novo.agent = agent
		if entry.has("scene"):
			novo.scene = str(entry.scene)
		if tem_decisao:
			novo.decision = _decision(str(entry.decision), agent, agora)
		else:
			novo.test = {"state": "to_test", "batch": nome, "round": 1, "at": agora, "by": agent}
		Store.save(repo, novo)
		lines.append(_batch_line(novo, true, tem_decisao))
	lines.append("Batch %s: %d card(s)." % [nome, (d.items as Array).size()])
	return {"code": code, "lines": lines}


static func _decision(options: String, agent: String, agora: int) -> Dictionary:
	return {"options": options if options in ["yes_no", "do_skip"] else "yes_no", "answer": "", "at": agora, "by": agent}


## `notes` plus a "- [ ] check" line for each check whose text is not in the checklist yet.
static func _add_checks(notes: String, checks: Array) -> String:
	var tem: Array = Store.checklist(notes).map(func(e: Dictionary) -> String: return str(e.text))
	var out: String = notes
	for c: Variant in checks:
		var texto: String = str(c).strip_edges()
		if texto == "" or tem.has(texto):
			continue
		if out != "" and not out.ends_with("\n"):
			out += "\n"
		out += "- [ ] " + texto
		tem.append(texto)
	return out


static func _batch_line(item: Dictionary, novo: bool, decision: bool) -> String:
	var pre: String = "new #%s" % item.id if novo else "#%s" % item.id
	if decision:
		return "%s decision \"%s\"" % [pre, item.get("title", "")]
	var t: Dictionary = item.get("test", {})
	return "%s to_test round %d \"%s\"" % [pre, int(t.get("round", 1)), item.get("title", "")]


# ---------- fixed / comment ----------

static func fixed(repo: String, id: String, note: String, agent: String) -> Dictionary:
	var item: Variant = _load(repo, id)
	if not item is Dictionary:
		return {"code": 1, "lines": PackedStringArray(["ERROR: no card #%s" % id])}
	var old: Variant = item.get("test")
	var t: Dictionary = (old as Dictionary).duplicate() if old is Dictionary else {}
	t.state = "fixed"
	t.round = int(t.get("round", 0)) + 1
	t.at = int(Time.get_unix_time_from_system())
	t.by = agent
	var linhas: PackedStringArray = str(item.notes).split("\n")
	var re: RegEx = RegEx.create_from_string("^(\\s*)- \\[!\\] ")
	var trocou: int = 0
	for i: int in linhas.size():
		if re.search(linhas[i]):
			linhas[i] = re.sub(linhas[i], "$1- [~] ")
			trocou += 1
	var changes: Dictionary = {"test": t, "notes": "\n".join(linhas)}
	if note.strip_edges() != "":
		changes.comments = (item.comments as Array) + [Store.new_comment(item, G.user_name(repo), note, agent)]
	Store.patch(repo, id, changes, agent)
	return {"code": 0, "lines": PackedStringArray(["#%s fixed round %d (%d check(s) to test again) \"%s\"" % [id, t.round, trocou, item.title]])}


static func comment(repo: String, id: String, text: String, agent: String) -> Dictionary:
	var item: Variant = _load(repo, id)
	if not item is Dictionary:
		return {"code": 1, "lines": PackedStringArray(["ERROR: no card #%s" % id])}
	var com: Dictionary = Store.new_comment(item, G.user_name(repo), text, agent)
	Store.patch(repo, id, {"comments": (item.comments as Array) + [com]})
	return {"code": 0, "lines": PackedStringArray(["#%s comment added \"%s\"" % [id, item.title]])}


static func _load(repo: String, id: String) -> Variant:
	var path: String = Store.file_of(repo, id)
	return Store.parse(FileAccess.get_file_as_string(path)) if path != "" else null


static func _opt(a: Array, flag: String, default: String) -> String:
	var i: int = a.find(flag)
	if i >= 0 and i + 1 < a.size():
		var v: String = str(a[i + 1])
		a.remove_at(i + 1)
		a.remove_at(i)
		return v
	return default


static func _usage() -> Dictionary:
	return {"code": 1, "lines": PackedStringArray([
		"usage: bash tools/gpc/gpc_tasks.sh <command> [--repo <path>]",
		"  read [--peek] [--all] [--as <name>]",
		"  batch <file.json>",
		"  fixed <id> \"<note>\" [--agent <name>]",
		"  comment <id> \"<text>\" [--agent <name>]",
	])}
