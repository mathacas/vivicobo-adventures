extends SceneTree
## GPC Toolkit command line. Called by tools/gpc/toolkit.sh (run that, not this):
##   toolkit.sh status | verify
##   toolkit.sh install [--to <project>] [--version X.Y.Z] [--source <url|folder>] [--packages a,b]
##                      [--pixel-art yes|no] [--base-height N]
##   toolkit.sh update [X.Y.Z] [--source <url|folder>] [--keep-edits | --save-edits | --discard-edits] [--dry-run]
##   toolkit.sh migrate --from X.Y.Z [--to-version X.Y.Z] [--source <folder>] [--to <project>]
##   toolkit.sh adopt [--source <url|folder>] [--origin a,b]
## The project is this Godot project unless --to says otherwise. Without --version and --source,
## install copies from this folder's working copy (dev mode). The last line is always
## "TOOLKIT: ok", "TOOLKIT: N edited" or "TOOLKIT: error ...". Exit code: 0 ok, 1 edited,
## 2 needs a choice (edited files on update), 3 error.

const Core := preload("res://addons/gpc_master_tool/toolkit_core.gd")

var _opts := {}
var _pos: Array = []


func _initialize() -> void:
	quit(_run(OS.get_cmdline_user_args()))


func _run(args: PackedStringArray) -> int:
	var i := 0
	while i < args.size():
		var a := args[i]
		if a.begins_with("--"):
			var key := a.trim_prefix("--")
			if key in ["keep-edits", "save-edits", "discard-edits", "dry-run"]:
				_opts[key] = true
			elif i + 1 < args.size():
				_opts[key] = args[i + 1]
				i += 1
		else:
			_pos.append(a)
		i += 1
	var cmd := String(_pos[0]) if not _pos.is_empty() else "status"
	var here := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var project := String(_opts.get("to", here)).replace("\\", "/").trim_suffix("/")
	if not FileAccess.file_exists(project.path_join("project.godot")):
		return _fail("no project.godot in %s" % project)
	match cmd:
		"status":
			return _status(project)
		"verify":
			return _verify(project)
		"install":
			return _install(project, here)
		"update":
			return _update(project, here)
		"migrate":
			return _migrate(project, here)
		"adopt":
			return _adopt(project, here)
	return _fail("unknown command %s" % cmd)


func _status(project: String) -> int:
	var lock := Core.read_lock(project)
	if lock.is_empty():
		print("no %s: nothing installed" % Core.LOCK_FILE)
		print("TOOLKIT: ok")
		return 0
	print("version %s (release %s, commit %s) from %s" % [lock.get("version", "?"), lock.get("release", "?"), lock.get("commit", "?"), lock.get("source", "?")])
	for id: String in lock.get("packages", {}):
		print("  %s %s" % [id, lock.packages[id]])
	if not (lock.get("origin", []) as Array).is_empty():
		print("  origin of: %s" % ", ".join(PackedStringArray(lock.origin)))
	print("debug kit skin: %s" % _skin_of(project))
	return _verify(project)


func _verify(project: String) -> int:
	var v := Core.verify(project)
	for p: String in v.edited:
		print("edited: %s" % p)
	for p: String in v.missing:
		print("missing: %s" % p)
	print(v.line)
	return 0 if v.ok else 1


func _source(project: String, here: String) -> Dictionary:
	var version := String(_opts.get("version", _pos[1] if _pos.size() > 1 else ""))
	var src := String(_opts.get("source", "")).replace("\\", "/")
	if src == "":
		var lock := Core.read_lock(project)
		if version == "" and lock.is_empty():
			src = here  # bootstrap from this working copy (dev mode)
		else:
			src = String(lock.get("source", ""))
			if src == "":
				src = here
	return Core.fetch(src, version)


func _install(project: String, here: String) -> int:
	var source := _source(project, here)
	if not source.ok:
		return _fail(source.error)
	var opts := {"on_edit": _on_edit()}
	if _opts.has("pixel-art"):
		opts.pixel_art = String(_opts["pixel-art"]) in ["yes", "true", "1", "sim"]
	if _opts.has("base-height"):
		opts.base_height = String(_opts["base-height"]).to_int()
	var pkgs := PackedStringArray(String(_opts.get("packages", "")).split(",", false))
	var plan := Core.plan_update(project, source, pkgs)
	if not plan.ok:
		return _fail(plan.error)
	return _do(project, source, plan, opts)


func _update(project: String, here: String) -> int:
	if Core.read_lock(project).is_empty():
		return _fail("no %s: run install first" % Core.LOCK_FILE)
	var source := _source(project, here)
	if not source.ok:
		return _fail(source.error)
	var plan := Core.plan_update(project, source)
	if not plan.ok:
		return _fail(plan.error)
	return _do(project, source, plan, {"on_edit": _on_edit()})


func _do(project: String, source: Dictionary, plan: Dictionary, opts: Dictionary) -> int:
	print("%s -> %s (%s) into %s" % [plan.from, source.version, ", ".join(plan.packages), project])
	for a: Dictionary in plan.actions:
		if a.action != Core.ACT_SAME and a.action != Core.ACT_KEEP:
			print("  %s %s" % [a.action, a.path])
	if int(plan.get("seed_updated", 0)) > 0:
		print("updated %d seed files you never edited" % plan.seed_updated)
	if int(plan.seed_changed) > 0:
		print("the new seed changed in %d files (yours were kept)" % plan.seed_changed)
	if _opts.has("dry-run"):
		print("dry run: nothing written")
		print("TOOLKIT: ok" if int(plan.edited) == 0 else "TOOLKIT: %d edited" % plan.edited)
		return 0
	if int(plan.edited) > 0 and not _choice_given():
		print("TOOLKIT: %d edited (choose --keep-edits, --save-edits or --discard-edits)" % plan.edited)
		return 2
	var res := Core.apply(project, source, plan, opts)
	for line: String in res.log:
		print("  " + line)
	if res.restart_editor:
		print("the GPC Master Tool changed: restart the Godot editor")
	if plan.packages.has("ds_hd") and _skin_of(project) != "hd":
		print("ds_hd installed: to turn the hd Debug Kit on, set in Project Settings (project.godot, [gpc_debug_kit]): ui/skin=\"hd\"")
	if not res.ok:
		return _fail(res.error)
	return _verify(project)


func _migrate(project: String, here: String) -> int:
	if not _opts.has("from"):
		return _fail("migrate needs --from X.Y.Z")
	var src := String(_opts.get("source", here))
	var to := String(_opts.get("to-version", Core.read_release(src)))
	var log: Array = []
	var ok := Core.run_migrations(project, src, String(_opts.from), to, log)
	for line: String in log:
		print("  " + line)
	if not ok:
		return _fail("a migration failed")
	print("TOOLKIT: ok")
	return 0


func _adopt(project: String, here: String) -> int:
	var source := _source(project, here)
	if not source.ok:
		return _fail(source.error)
	var origin := PackedStringArray(String(_opts.get("origin", "")).split(",", false))
	var res := Core.adopt(project, source, origin)
	if not res.ok:
		return _fail(res.error)
	return _verify(project)


func _on_edit() -> String:
	if _opts.has("discard-edits"):
		return Core.EDIT_DISCARD
	if _opts.has("save-edits"):
		return Core.EDIT_SAVE
	return Core.EDIT_KEEP


func _choice_given() -> bool:
	return _opts.has("keep-edits") or _opts.has("save-edits") or _opts.has("discard-edits")


func _fail(msg: String) -> int:
	print("TOOLKIT: error %s" % msg)
	return 3


## The Debug Kit skin a project chose (Project Setting gpc_debug_kit/ui/skin; "pixel" when unset).
func _skin_of(project: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(project.path_join("project.godot")) != OK:
		return "pixel"
	return String(cfg.get_value("gpc_debug_kit", "ui/skin", "pixel"))
