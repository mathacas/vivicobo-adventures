@tool
extends RefCounted
## GPC Git's QA strip: runs the project's runners (built on tools/gpc/qa/qa_lib.sh) and reads the
## summary they leave behind. The runners and their files belong to the project:
##   smoke: tools/tests/smoke_rapido.sh  -> .gpc/internal/smoke_last.txt
##   QA:    tools/tests/qa_marco.sh      -> .gpc/internal/qa_last.txt
## A *_last.txt file is "# YYYY-MM-DD HH:MM <TITLE> (<N>s)", the new/gone lists, and the last line
## "<LABEL>: <N> REGRESSÕES NOVAS | <K> conhecidas | <G> conhecidas que sumiram ...".
## The pt-BR words are the runners' output (the tests read them), not tool UI.

const G = preload("res://addons/gpc_master_tool/gpc_git.gd")

const KINDS: Dictionary = {
	"smoke": {"name": "Smoke", "script": "tools/tests/smoke_rapido.sh", "last": ".gpc/internal/smoke_last.txt",
			"tip": "Quick test (~1 min): compiles everything, architecture, collision, 1 UI, GPC tools intact."},
	"qa": {"name": "QA", "script": "tools/tests/qa_marco.sh", "last": ".gpc/internal/qa_last.txt",
			"tip": "Full battery before a milestone (takes several minutes)."},
}
## The last QA counts as old after this many days, or this many commits since it ran.
const STALE_DAYS: float = 2.0
const STALE_COMMITS: int = 10


static func has_runner(repo: String, kind: String) -> bool:
	return FileAccess.file_exists(repo.path_join(KINDS[kind].script))


## Reads the last summary of `kind`. {exists, unix (file time), when ("HH:MM"), date, secs,
## new (-1 = unknown), known, partial (QA_ONLY run), text}.
static func read_last(repo: String, kind: String) -> Dictionary:
	var caminho: String = repo.path_join(KINDS[kind].last)
	if not FileAccess.file_exists(caminho):
		return {"exists": false, "new": -1}
	var r: Dictionary = parse_last(FileAccess.get_file_as_string(caminho))
	r.exists = true
	r.unix = FileAccess.get_modified_time(caminho)
	return r


## Parses the text of a *_last.txt file (pure: tested in tests/qa_strip_check.gd).
static func parse_last(text: String) -> Dictionary:
	var r: Dictionary = {"when": "", "date": "", "secs": -1, "new": -1, "known": 0, "partial": false,
			"text": text.strip_edges(), "lines": PackedStringArray()}
	var linhas: PackedStringArray = text.replace("\r", "").split("\n", false)
	if linhas.is_empty():
		return r
	var cab: String = linhas[0]
	if cab.begins_with("# "):
		var partes: PackedStringArray = cab.substr(2).split(" ", false)
		if partes.size() >= 2:
			r.date = partes[0]
			r.when = partes[1]
		r.partial = "(só:" in cab
		var abre: int = cab.rfind("(")
		if abre >= 0 and cab.ends_with("s)"):
			r.secs = cab.substr(abre + 1, cab.length() - abre - 3).to_int()
	var re: RegEx = RegEx.create_from_string("^\\S+: (\\d+) \\S+.*?\\| (\\d+) ")
	for i: int in range(linhas.size() - 1, -1, -1):
		var m: RegExMatch = re.search(linhas[i])
		if m:
			r.new = m.get_string(1).to_int()
			r.known = m.get_string(2).to_int()
			break
	# The failure lines listed under "Novas:" (indented), for the alert.
	var em_novas: bool = false
	var novas: PackedStringArray = []  # packed arrays copy on read: fill locally, then store
	for l: String in linhas:
		if l.begins_with("Novas:"):
			em_novas = true
		elif l.begins_with("  ") and em_novas:
			novas.append(l.strip_edges())
		else:
			em_novas = false
	r.lines = novas
	return r


## Short text for the strip: "ok", "1 new regression", "no run yet"; `+ " · old"` when stale.
static func summary(info: Dictionary, stale: bool = false) -> String:
	if not info.get("exists", false):
		return "never run here"
	var n: int = info.get("new", -1)
	var t: String = "ok" if n == 0 else ("%d new regression%s" % [n, "" if n == 1 else "s"] if n > 0 else "unknown result")
	if info.get("partial", false):
		t += " (partial)"
	if stale:
		t += " · old"
	return t


## Stale = older than STALE_DAYS, or STALE_COMMITS+ commits since it ran.
static func is_stale(info: Dictionary, commits_since: int, now_unix: float) -> bool:
	if not info.get("exists", false):
		return true
	return now_unix - float(info.get("unix", 0)) > STALE_DAYS * 86400.0 or commits_since >= STALE_COMMITS


## Smoke can be skipped on Send: it passed (full run) after the newest change and the last commit.
## `newest_change` = newest mtime of the changed files; `head_unix` = time of the HEAD commit.
static func smoke_still_good(info: Dictionary, newest_change: int, head_unix: int) -> bool:
	return info.get("exists", false) and info.get("new", -1) == 0 and not info.get("partial", false) \
			and int(info.get("unix", 0)) >= newest_change and int(info.get("unix", 0)) >= head_unix


## Starts a runner with its output piped (stdout + stderr together). {} when it can't start.
## Returns {"stdio": FileAccess, "pid": int}.
static func start(repo: String, kind: String) -> Dictionary:
	var bash: String = G.bash_path(repo)
	if bash.is_empty() or not has_runner(repo, kind):
		return {}
	var script: String = repo.path_join(KINDS[kind].script)
	# exec: the pid is the runner's own; 2>&1 so a full stderr pipe never blocks it.
	var args: PackedStringArray = ["-c", G._escapar_windows("exec bash \"$0\" 2>&1"), script]
	var info: Dictionary = OS.execute_with_pipe(bash, args, true)
	if info.is_empty():
		return {}
	return {"stdio": info.stdio, "pid": int(info.pid)}


## Stops a runner and everything it started (Godot included).
static func stop(pid: int) -> void:
	if pid <= 0:
		return
	if OS.get_name() == "Windows":
		OS.execute("taskkill", ["/T", "/F", "/PID", str(pid)], [], true)
	else:
		OS.kill(pid)
