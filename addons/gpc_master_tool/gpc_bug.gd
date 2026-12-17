extends Node
## GPC Bug: the GPC Tasks board as the destination ("sink") of the Debug Kit's bug reporter
## (Ctrl+B, docs/arquitetura.md rule 68). The kit captures the screen and opens the dialog; this
## node only writes the task through gpc_tasks_store.gd (the only one that knows the task format).
##   Bug  -> type "bug", status "backlog"
##   Idea -> type "idea" (the ideas board is the type filter)
##   image -> .gpc/tasks/shots/<id>.png, field shot = "shots/<id>.png"
## Editor only: in an exported build it does nothing and the kit falls back to its outbox
## (user://bug_reports/). Without the kit (/root/DebugKit) it does nothing either.
## Registered as the "GpcBug" autoload (project.godot / plugin Master Tool GPC).

const G = preload("res://addons/gpc_master_tool/gpc_git.gd")
const Store = preload("res://addons/gpc_master_tool/gpc_tasks_store.gd")

const KIND_LABELS := {"bug": "Bug", "idea": "Idea"}

## The repository folder (tests point it at a fake one).
var repo := ""

var _people_cache := PackedStringArray()


func _ready() -> void:
	if not OS.has_feature("editor"):
		return
	if repo == "":
		repo = ProjectSettings.globalize_path("res://")
	_register.call_deferred()


## Joins the Debug Kit as its sink (the kit never knows the board).
func _register() -> void:
	var kit := get_node_or_null(^"/root/DebugKit")
	if kit and kit.has_method(&"register_sink"):
		kit.call(&"register_sink", self)


## Writes the report as a task. `report` is the kit's BugReport (read by field name).
## {ok, id, folder ("": nothing to open), message}.
func submit(report: Object) -> Dictionary:
	if repo == "":
		return {"ok": false, "id": "", "message": "GPC Bug has no repository"}
	var kind: String = str(report.call(&"kind_name"))
	var me: String = G.user_name(repo)
	var item: Dictionary = Store.new_item(repo, kind, me, Store.read_local(repo))
	item.title = str(report.get(&"title"))
	item.assignee = str(report.get(&"assignee"))
	item.scene = str(report.get(&"scene"))
	var text: String = str(report.get(&"text"))
	var context: String = "Reported while playing (%s)" % str(report.get(&"when"))
	if item.scene != "":
		context += " in " + item.scene
	item.notes = (text + "\n\n" if text != "" else "") + context + "."
	# The board has no tags field: tags, context and the log tail go in the notes.
	var tags: PackedStringArray = PackedStringArray(report.get(&"tags")) if report.get(&"tags") != null else PackedStringArray()
	if not tags.is_empty():
		item.notes += "\n\nTags: " + ", ".join(tags)
	var lines: PackedStringArray = report.call(&"context_lines") if report.has_method(&"context_lines") else PackedStringArray()
	if not lines.is_empty():
		item.notes += "\n\nContext:\n" + "\n".join(lines)
	var log_lines: PackedStringArray = PackedStringArray(report.get(&"log_lines")) if report.get(&"log_lines") != null else PackedStringArray()
	if not log_lines.is_empty():
		item.notes += "\n\nLog (last %d lines):\n%s" % [log_lines.size(), "\n".join(log_lines)]
	var image: Image = report.get(&"image") as Image
	if image:
		var path: String = Store.shot_path(repo, item.id, "png")
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var err: Error = image.save_png(path)
		if err != OK:
			return {"ok": false, "id": item.id, "message": "Could not save the screenshot (%s)" % error_string(err)}
		item.shot = Store.SHOTS + "/" + item.id + ".png"
	Store.save(repo, item)
	return {"ok": true, "id": item.id, "folder": "",
			"message": "Task created on the board: %s #%s (Share board in GPC Tasks so the team sees it)"
			% [KIND_LABELS.get(kind, "Task"), item.id]}


## Who can be assigned: the people of the git repository (unique authors of `git log`, names after
## the .mailmap), not the AI chats. Read once and kept. No git = the board's team list.
func people() -> PackedStringArray:
	if _people_cache.is_empty():
		_people_cache = git_authors(repo)
		if _people_cache.is_empty():
			for n: String in Store.TEAM:
				_people_cache.append(n)
	return _people_cache


## Unique commit authors, most commits first (empty without git).
static func git_authors(repo_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	if repo_path == "" or not DirAccess.dir_exists_absolute(repo_path.path_join(".git")):
		return out
	var res: Dictionary = G.run(repo_path, ["log", "--format=%aN"])
	if int(res.get("code", 1)) != 0:
		return out
	var count := {}
	for line: String in str(res.get("out", "")).split("\n", false):
		var n := line.strip_edges()
		if n != "":
			count[n] = int(count.get(n, 0)) + 1
	var names: Array = count.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return count[a] > count[b] if count[a] != count[b] else a < b)
	for n: String in names:
		out.append(n)
	return out
