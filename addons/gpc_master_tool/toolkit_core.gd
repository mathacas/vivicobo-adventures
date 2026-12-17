@tool
extends RefCounted
## GPC Toolkit core (no UI): installs, updates and verifies the GPC tools inside a Godot project.
## Used by the GPC Toolkit dock and by `tools/gpc/toolkit.sh` (toolkit_cli.gd).
## Design: planos/ferramentas-gpc.md (R.2 to R.5) in the GPC World.
##
## Every path here is an absolute OS path with "/" (never res://), so the same code works on the
## project that runs it and on another project (bootstrap: `toolkit.sh install --to <project>`).
## Project files are addressed by their path relative to the project root ("addons/x/y.gd").
##
## Modes (packages.json, per file glob):
##  - managed:  copied; updated when nobody touched it; editing it in the game is forbidden
##              (verify fails).
##  - seed:     copied only when missing; then the project owns it. An update only rewrites it
##              while it still equals the copy the lock recorded (the project never edited it).
##  - template: like seed, but `<PROJETO>` and friends are replaced on the copy.
##
## Hashes: SHA-256 of the file; text files (no NUL byte) drop every CR first, so a CRLF checkout
## on another machine does not look like an edit.

const LOCK_FILE := "gpc_tools.lock.json"
const PACKAGES_FILE := "packages.json"
const VERSION_FILE := "VERSION"
const MIGRATIONS_DIR := "migrations"
const LOCK_FORMAT := 1
const MODE_MANAGED := "managed"
const MODE_SEED := "seed"
const MODE_TEMPLATE := "template"
## Files under this folder are the toolkit itself: changing them asks for an editor restart.
const MASTER_TOOL_DIR := "addons/gpc_master_tool/"
## Folder (inside the project) where "save the edit" writes its patches.
const PATCH_DIR := ".gpc/internal/toolkit"
## Never scanned when expanding globs.
const SKIP_DIRS: PackedStringArray = [".git", ".godot"]

## What `plan_update` decides for each file.
const ACT_ADD := "add"            ## missing in the project: copy.
const ACT_UPDATE := "update"      ## managed, untouched, new content: overwrite.
const ACT_SAME := "same"          ## managed, already equal to the source.
const ACT_EDITED := "edited"      ## managed, changed in the project: needs a choice.
const ACT_KEEP := "keep"          ## seed/template already in the project: left alone.
const ACT_SEED_UPDATE := "seed_update"  ## seed the project never edited, new content: overwrite.
const ACT_REMOVE := "remove"      ## managed, gone from the source, untouched: delete.
const ACT_REMOVE_EDITED := "remove_edited"  ## managed, gone from the source, but edited.
const ACT_DROP := "drop"          ## seed/template gone from the source: file stays, leaves the lock.

## How `apply` treats an edited managed file.
const EDIT_KEEP := "keep"         ## keep the project's copy (verify keeps failing).
const EDIT_DISCARD := "discard"   ## overwrite with the source.
const EDIT_SAVE := "save"         ## write a patch to PATCH_DIR, then overwrite.


# --- Source ---------------------------------------------------------------------------------------

## Gets a source tree to install from. Returns {ok, error, dir, version, release, commit, url}.
## - `version` empty and `source` a local folder: dev mode, straight from that working copy
##   (lock version "dev+<commit>").
## - otherwise `source` is a git URL (or a local repository) and `version` a tag without the "v"
##   (empty = newest tag). Uses one mirror per source in `cache_dir` and extracts the tag with
##   `git archive --format=zip` + ZIPReader.
static func fetch(source: String, version: String = "", cache_dir: String = "") -> Dictionary:
	if version == "" and DirAccess.dir_exists_absolute(source):
		var dir := source.simplify_path()
		if not FileAccess.file_exists(dir.path_join(PACKAGES_FILE)):
			return _err("no %s in %s" % [PACKAGES_FILE, dir])
		var commit := _git_line(["rev-parse", "--short", "HEAD"], dir)
		var url := _git_line(["remote", "get-url", "origin"], dir)
		return {
			"ok": true, "error": "", "dir": dir, "commit": commit,
			"version": "dev+" + (commit if commit != "" else "local"),
			"release": read_release(dir), "url": url if url != "" else dir,
		}
	if cache_dir == "":
		cache_dir = OS.get_data_dir().path_join("gpc_tools")
	DirAccess.make_dir_recursive_absolute(cache_dir)
	var mirror := cache_dir.path_join(source.md5_text().left(12) + ".git")
	var res: Dictionary
	if DirAccess.dir_exists_absolute(mirror) and git(["-C", mirror, "rev-parse", "--git-dir"]).code != 0:
		remove_tree(mirror)  # half-deleted or broken mirror: clone again
	if DirAccess.dir_exists_absolute(mirror):
		res = git(["-C", mirror, "remote", "update", "--prune"])
	else:
		res = git(["clone", "--mirror", "--quiet", source, mirror])
	if res.code != 0:
		return _err("git could not reach %s: %s" % [source, res.out])
	if version == "":
		version = latest_tag(mirror)
		if version == "":
			return _err("no vX.Y.Z tag in %s" % source)
	var tag := "v" + version
	var commit := _git_line(["-C", mirror, "rev-list", "-n", "1", tag], "")
	if commit == "":
		return _err("tag %s not found in %s" % [tag, source])
	var out_dir := cache_dir.path_join("extract").path_join(version)
	var zip := cache_dir.path_join("extract").path_join(version + ".zip")
	remove_tree(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	res = git(["-C", mirror, "archive", "--format=zip", "-o", zip, tag])
	if res.code != 0:
		return _err("git archive failed: %s" % res.out)
	var err := _unzip(zip, out_dir)
	DirAccess.remove_absolute(zip)
	if err != "":
		return _err(err)
	return {
		"ok": true, "error": "", "dir": out_dir, "commit": commit.left(7), "version": version,
		"release": read_release(out_dir, version), "url": source,
	}


## Newest "vX.Y.Z" tag of a repository ("" if none), without the "v".
static func latest_tag(repo: String) -> String:
	var res := git(["-C", repo, "tag", "-l", "v*"])
	var best := ""
	var rx := RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+$")
	for line in String(res.out).split("\n", false):
		var v := line.strip_edges().trim_prefix("v")
		if rx.search(v):
			if best == "" or compare_versions(v, best) > 0:
				best = v
	return best


## Content of the source's VERSION file ("0.0.0" when missing).
static func read_release(source_dir: String, fallback: String = "0.0.0") -> String:
	var path := source_dir.path_join(VERSION_FILE)
	if not FileAccess.file_exists(path):
		return fallback
	var v := FileAccess.get_file_as_string(path).strip_edges()
	return v if v != "" else fallback


## packages.json of a source ({} on error).
static func load_manifest(source_dir: String) -> Dictionary:
	var data: Variant = read_json(source_dir.path_join(PACKAGES_FILE))
	return data if data is Dictionary else {}


## Package dictionaries by id.
static func manifest_packages(manifest: Dictionary) -> Dictionary:
	var out := {}
	for p: Dictionary in manifest.get("packages", []):
		out[String(p.get("id", ""))] = p
	return out


## Expands `wanted` with its dependencies. Empty `wanted` = every package that has files.
static func resolve_packages(manifest: Dictionary, wanted: PackedStringArray) -> PackedStringArray:
	var by_id := manifest_packages(manifest)
	var queue: Array = []
	if wanted.is_empty():
		for id: String in by_id:
			if not (by_id[id].get("files", []) as Array).is_empty():
				queue.append(id)
	else:
		queue.append_array(Array(wanted))
	var out := PackedStringArray()
	while not queue.is_empty():
		var id: String = queue.pop_front()
		if out.has(id) or not by_id.has(id):
			continue
		out.append(id)
		for dep: String in by_id[id].get("depends", []):
			queue.append(dep)
	return out


## Files a package puts in the project: [{src, path, mode, package}] (src relative to the source,
## path relative to the project). Each "files" entry: {glob, mode, dest?}. `dest` rewrites the
## glob's fixed folder ("templates/ai_team/docs/**" + dest "docs/" -> "docs/<rest>"); for a glob
## without wildcards it is the target file (or folder, when it ends with "/").
static func package_files(source_dir: String, package: Dictionary) -> Array:
	var out: Array = []
	var all := list_files(source_dir)
	for entry: Dictionary in package.get("files", []):
		var glob := String(entry.get("glob", ""))
		var mode := String(entry.get("mode", MODE_MANAGED))
		var dest := String(entry.get("dest", ""))
		var base := _glob_base(glob)
		var rx := _glob_regex(glob)
		for rel: String in all:
			if not rx.search(rel):
				continue
			var path := rel
			if dest != "":
				if base == glob:
					path = dest + rel.get_file() if dest.ends_with("/") else dest
				else:
					path = dest + rel.substr(base.length())
			out.append({"src": rel, "path": path, "mode": mode, "package": String(package.get("id", ""))})
	return out


# --- Plan and apply -------------------------------------------------------------------------------

## Compares the source with the project. `packages` empty = the lock's packages (or every package
## with files on a first install). Packages in the lock's "origin" are skipped (this project is
## where they are made). Returns {ok, error, actions, counts, edited, seed_changed, seed_updated,
## from, to, packages, restart_editor}; each action: {path, src, mode, package, action, src_hash, cur_hash}.
static func plan_update(project_root: String, source: Dictionary, packages: PackedStringArray = PackedStringArray()) -> Dictionary:
	if not source.get("ok", false):
		return _err(String(source.get("error", "no source")))
	var manifest := load_manifest(source.dir)
	if manifest.is_empty():
		return _err("bad %s in %s" % [PACKAGES_FILE, source.dir])
	var lock := read_lock(project_root)
	var origin := PackedStringArray(lock.get("origin", []))
	if packages.is_empty() and lock.has("packages"):
		packages = PackedStringArray((lock.packages as Dictionary).keys())
	packages = resolve_packages(manifest, packages)
	var by_id := manifest_packages(manifest)
	var vars := template_vars(project_root)
	var locked := {}
	for f: Dictionary in lock.get("files", []):
		locked[String(f.path)] = f
	var actions: Array = []
	var seen := {}
	var chosen := PackedStringArray()
	for id: String in packages:
		if origin.has(id):
			continue
		chosen.append(id)
		for f: Dictionary in package_files(source.dir, by_id[id]):
			var path: String = f.path
			if seen.has(path):
				continue
			seen[path] = true
			var src_abs := String(source.dir).path_join(f.src)
			var src_hash := ""
			if f.mode == MODE_TEMPLATE:
				src_hash = text_hash(render_template(FileAccess.get_file_as_string(src_abs), vars))
			else:
				src_hash = file_hash(src_abs)
			var abs := project_root.path_join(path)
			var exists := FileAccess.file_exists(abs)
			var cur_hash := file_hash(abs) if exists else ""
			var a := f.duplicate()
			a.src_hash = src_hash
			a.cur_hash = cur_hash
			a.lock_hash = String(locked[path].hash) if locked.has(path) else ""
			if f.mode == MODE_MANAGED:
				if not exists:
					a.action = ACT_ADD
				elif cur_hash == src_hash:
					a.action = ACT_SAME
				elif locked.has(path) and cur_hash == a.lock_hash:
					a.action = ACT_UPDATE
				else:
					a.action = ACT_EDITED
			elif not exists:
				# Seed and template: only copied when the project never had them.
				a.action = ACT_ADD if not locked.has(path) else ACT_KEEP
			elif cur_hash == src_hash:
				a.action = ACT_SAME
			elif f.mode == MODE_SEED and a.lock_hash != "" and cur_hash == a.lock_hash:
				# Still the copy the lock recorded: the project never edited it, so it follows the
				# source (managed files may call the newer seed API).
				a.action = ACT_SEED_UPDATE
			else:
				a.action = ACT_KEEP
			actions.append(a)
	# Files the lock knows that the new source dropped.
	for path: String in locked:
		var f: Dictionary = locked[path]
		if seen.has(path) or not chosen.has(String(f.get("package", ""))):
			continue
		var a := {"path": path, "src": "", "mode": f.mode, "package": f.get("package", ""),
			"src_hash": "", "lock_hash": f.hash, "cur_hash": ""}
		var abs := project_root.path_join(path)
		if f.mode != MODE_MANAGED:
			a.action = ACT_DROP
		elif not FileAccess.file_exists(abs):
			a.action = ACT_DROP
		else:
			a.cur_hash = file_hash(abs)
			a.action = ACT_REMOVE if a.cur_hash == f.hash else ACT_REMOVE_EDITED
		actions.append(a)
	actions.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return String(x.path) < String(y.path))
	var counts := {}
	var edited := 0
	var seed_changed := 0
	var seed_updated := 0
	var restart := false
	for a: Dictionary in actions:
		counts[a.action] = int(counts.get(a.action, 0)) + 1
		if a.action == ACT_EDITED or a.action == ACT_REMOVE_EDITED:
			edited += 1
		if a.action == ACT_KEEP and a.lock_hash != "" and a.src_hash != a.lock_hash:
			seed_changed += 1
		if a.action == ACT_SEED_UPDATE:
			seed_updated += 1
		if String(a.path).begins_with(MASTER_TOOL_DIR) and a.action in [ACT_ADD, ACT_UPDATE, ACT_REMOVE, ACT_EDITED, ACT_REMOVE_EDITED]:
			restart = true
	return {
		"ok": true, "error": "", "actions": actions, "counts": counts, "edited": edited,
		"seed_changed": seed_changed, "seed_updated": seed_updated, "packages": chosen, "restart_editor": restart,
		"from": String(lock.get("release", "0.0.0")), "to": String(source.release),
	}


## Applies a plan: copies, overwrites, removes, runs the migrations between the lock's release and
## the source's, and writes the lock. options: on_edit (EDIT_KEEP / EDIT_DISCARD / EDIT_SAVE,
## default keep), pixel_art (bool), base_height (int), migrate (bool, default true).
## Returns {ok, error, log, written, removed, patch, restart_editor}.
static func apply(project_root: String, source: Dictionary, plan: Dictionary, options: Dictionary = {}) -> Dictionary:
	if not plan.get("ok", false):
		return _err(String(plan.get("error", "bad plan")))
	var on_edit := String(options.get("on_edit", EDIT_KEEP))
	var log: Array = []
	var vars := template_vars(project_root)
	var lock := read_lock(project_root)
	var files := {}
	for f: Dictionary in lock.get("files", []):
		files[String(f.path)] = f
	var written := 0
	var removed := 0
	var patch := ""
	if on_edit == EDIT_SAVE and int(plan.edited) > 0:
		patch = _save_patch(project_root, source, plan)
		log.append("saved the edits to %s" % patch)
	for a: Dictionary in plan.actions:
		var path: String = a.path
		var abs := project_root.path_join(path)
		var src_abs := String(source.dir).path_join(String(a.src)) if String(a.src) != "" else ""
		var entry := {"path": path, "hash": a.src_hash, "mode": a.mode, "package": a.package}
		match String(a.action):
			ACT_ADD, ACT_UPDATE, ACT_SEED_UPDATE:
				_copy_entry(src_abs, abs, String(a.mode), vars)
				written += 1
				log.append("%s %s" % [a.action, path])
				files[path] = entry
			ACT_SAME:
				files[path] = entry
			ACT_EDITED:
				if on_edit == EDIT_KEEP:
					log.append("kept the edited %s" % path)
				else:
					_copy_entry(src_abs, abs, String(a.mode), vars)
					written += 1
					log.append("overwrote the edited %s" % path)
				files[path] = entry
			ACT_KEEP:
				if not files.has(path):
					files[path] = entry
			ACT_REMOVE:
				DirAccess.remove_absolute(abs)
				removed += 1
				log.append("removed %s" % path)
				files.erase(path)
			ACT_REMOVE_EDITED:
				if on_edit == EDIT_KEEP:
					log.append("kept the edited %s (the source dropped it; it leaves the lock)" % path)
				else:
					DirAccess.remove_absolute(abs)
					removed += 1
					log.append("removed the edited %s" % path)
				files.erase(path)
			ACT_DROP:
				files.erase(path)
	var ok := true
	if options.get("migrate", true):
		ok = run_migrations(project_root, String(source.dir), String(plan.from), String(plan.to), log)
	# Lock: what is installed now.
	var pkgs: Dictionary = lock.get("packages", {})
	var by_id := manifest_packages(load_manifest(source.dir))
	for id: String in plan.packages:
		pkgs[id] = String(by_id.get(id, {}).get("version", ""))
	var defaults := project_defaults(project_root)
	lock.format = LOCK_FORMAT
	lock.source = String(source.get("url", ""))
	lock.version = String(source.version)
	lock.release = String(source.release)
	lock.commit = String(source.get("commit", ""))
	lock.pixel_art = bool(options.get("pixel_art", lock.get("pixel_art", defaults.pixel_art)))
	lock.base_height = int(options.get("base_height", lock.get("base_height", defaults.base_height)))
	if not lock.has("origin"):
		lock.origin = []
	lock.packages = pkgs
	var list: Array = files.values()
	list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return String(x.path) < String(y.path))
	lock.files = list
	write_lock(project_root, lock)
	return {"ok": ok, "error": "" if ok else "a migration failed", "log": log, "written": written,
		"removed": removed, "patch": patch, "restart_editor": plan.restart_editor}


## Plan + apply in one call (bootstrap and CLI).
static func install(project_root: String, source: Dictionary, packages: PackedStringArray = PackedStringArray(), options: Dictionary = {}) -> Dictionary:
	var plan := plan_update(project_root, source, packages)
	if not plan.ok:
		return plan
	var res := apply(project_root, source, plan, options)
	res.plan = plan
	return res


## Writes a lock for files that are already in the project (no copying), e.g. the project where
## some packages are made: `origin` lists those packages (never installed or compared here).
## Managed files get the SOURCE hash, so a copy that differs shows up in `verify`.
static func adopt(project_root: String, source: Dictionary, origin: PackedStringArray, packages: PackedStringArray = PackedStringArray()) -> Dictionary:
	var lock := read_lock(project_root)
	lock.origin = Array(origin)
	write_lock(project_root, lock)
	var plan := plan_update(project_root, source, packages)
	if not plan.ok:
		return plan
	# Nothing is copied: only what already exists enters the lock.
	var kept: Array = []
	for a: Dictionary in plan.actions:
		if a.action == ACT_ADD:
			continue
		if a.action == ACT_EDITED or a.action == ACT_UPDATE:
			a = a.duplicate()
			a.action = ACT_SAME
		elif a.action == ACT_SEED_UPDATE:
			a = a.duplicate()
			a.action = ACT_KEEP
		kept.append(a)
	plan.actions = kept
	return apply(project_root, source, plan, {"migrate": false})


## Checks the managed files against the lock. Returns {ok, edited: [path], missing: [path], line}.
static func verify(project_root: String) -> Dictionary:
	var lock := read_lock(project_root)
	var edited: Array = []
	var missing: Array = []
	for f: Dictionary in lock.get("files", []):
		if String(f.mode) != MODE_MANAGED:
			continue
		var abs := project_root.path_join(String(f.path))
		if not FileAccess.file_exists(abs):
			missing.append(f.path)
		elif file_hash(abs) != String(f.hash):
			edited.append(f.path)
	var n := edited.size() + missing.size()
	return {"ok": n == 0, "edited": edited, "missing": missing,
		"line": "TOOLKIT: ok" if n == 0 else "TOOLKIT: %d edited" % n}


# --- Migrations -----------------------------------------------------------------------------------

## migrations/<version>_<subject>.gd of a source, sorted: [{version, name, path}].
static func list_migrations(source_dir: String) -> Array:
	var out: Array = []
	var dir := source_dir.path_join(MIGRATIONS_DIR)
	var names := DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()
	for name in names:
		if not name.ends_with(".gd"):
			continue
		out.append({"version": name.get_slice("_", 0), "name": name.get_basename(), "path": dir.path_join(name)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var c := compare_versions(String(x.version), String(y.version))
		return c < 0 if c != 0 else String(x.name) < String(y.name))
	return out


## Runs the migrations with from < version <= to. Each one is a script with
## `static func run(project_root: String, log: Array) -> bool` and must be idempotent.
static func run_migrations(project_root: String, source_dir: String, from_version: String, to_version: String, log: Array) -> bool:
	var ok := true
	for m: Dictionary in list_migrations(source_dir):
		if compare_versions(String(m.version), from_version) <= 0 or compare_versions(String(m.version), to_version) > 0:
			continue
		var script := GDScript.new()
		script.source_code = FileAccess.get_file_as_string(String(m.path))
		if script.reload() != OK:
			log.append("migration %s does not compile" % m.name)
			ok = false
			continue
		var res: Variant = script.call(&"run", project_root, log)
		log.append("migration %s: %s" % [m.name, "ok" if res else "FAILED"])
		ok = ok and bool(res)
	return ok


## Semver-ish compare ("1.10.0" > "1.9.2"; "dev+abc" counts as 0.0.0). -1, 0 or 1.
static func compare_versions(a: String, b: String) -> int:
	var pa := a.get_slice("+", 0).get_slice("-", 0).split(".")
	var pb := b.get_slice("+", 0).get_slice("-", 0).split(".")
	for i in 3:
		var x := pa[i].to_int() if i < pa.size() else 0
		var y := pb[i].to_int() if i < pb.size() else 0
		if x != y:
			return -1 if x < y else 1
	return 0


# --- Lock and project -----------------------------------------------------------------------------

static func read_lock(project_root: String) -> Dictionary:
	var data: Variant = read_json(project_root.path_join(LOCK_FILE))
	return data if data is Dictionary else {}


static func write_lock(project_root: String, lock: Dictionary) -> void:
	write_json(project_root.path_join(LOCK_FILE), lock)


## Defaults for a first install, read from project.godot: pixel art when the default texture
## filter is Nearest, base height = the viewport height.
static func project_defaults(project_root: String) -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(project_root.path_join("project.godot"))
	return {
		"pixel_art": int(cfg.get_value("rendering", "textures/canvas_textures/default_texture_filter", 1)) == 0,
		"base_height": int(cfg.get_value("display", "window/size/viewport_height", 648)),
	}


## What the templates replace. `<PROJETO>` / `<PROJECT>` = application/config/name.
static func template_vars(project_root: String) -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(project_root.path_join("project.godot"))
	var name := String(cfg.get_value("application", "config/name", project_root.get_file()))
	return {"<PROJETO>": name, "<PROJECT>": name}


static func render_template(text: String, vars: Dictionary) -> String:
	for k: String in vars:
		text = text.replace(k, String(vars[k]))
	return text


# --- Files ----------------------------------------------------------------------------------------

## SHA-256 of a file ("" if missing). Text files drop every CR first (CRLF == LF).
static func file_hash(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.find(0) == -1 and bytes.find(13) != -1:
		var clean := PackedByteArray()
		clean.resize(bytes.size())
		var n := 0
		for b in bytes:
			if b != 13:
				clean[n] = b
				n += 1
		clean.resize(n)
		bytes = clean
	return _sha256(bytes)


## Same hash as file_hash for a text written with this content.
static func text_hash(text: String) -> String:
	return _sha256(text.replace("\r", "").to_utf8_buffer())


## Every file under `root`, relative, with "/" (hidden files included, .git and .godot skipped).
static func list_files(root: String) -> PackedStringArray:
	var out := PackedStringArray()
	_list_into(root, "", out)
	out.sort()
	return out


static func remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		# git writes its objects read-only, and Windows refuses to delete those.
		FileAccess.set_read_only_attribute(path.path_join(f), false)
		DirAccess.remove_absolute(path.path_join(f))
	for sub in d.get_directories():
		remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)


static func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Tabs, sorted keys, trailing newline: stable diffs in git.
static func write_json(path: String, data: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t", true) + "\n")


## Runs git. Returns {code, out}.
static func git(args: PackedStringArray, cwd: String = "") -> Dictionary:
	var full := PackedStringArray()
	if cwd != "":
		full.append_array(["-C", cwd])
	full.append_array(args)
	var output: Array = []
	var code := OS.execute("git", full, output, true)
	return {"code": code, "out": "\n".join(PackedStringArray(output)).strip_edges()}


# --- Internals ------------------------------------------------------------------------------------

static func _err(msg: String) -> Dictionary:
	return {"ok": false, "error": msg}


static func _git_line(args: PackedStringArray, cwd: String) -> String:
	var res := git(args, cwd)
	return String(res.out).split("\n")[0].strip_edges() if res.code == 0 else ""


static func _sha256(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():  # update() refuses an empty buffer (empty file, e.g. tools/.gdignore)
		ctx.update(bytes)
	return ctx.finish().hex_encode()


static func _copy_entry(src_abs: String, dst_abs: String, mode: String, vars: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dst_abs.get_base_dir())
	if mode == MODE_TEMPLATE:
		var f := FileAccess.open(dst_abs, FileAccess.WRITE)
		if f:
			f.store_string(render_template(FileAccess.get_file_as_string(src_abs), vars))
	else:
		var f := FileAccess.open(dst_abs, FileAccess.WRITE)
		if f:
			f.store_buffer(FileAccess.get_file_as_bytes(src_abs))


## Writes the edited managed files as a patch (git diff when git is there; full copy otherwise).
static func _save_patch(project_root: String, source: Dictionary, plan: Dictionary) -> String:
	var rel := PATCH_DIR.path_join(Time.get_datetime_string_from_system().replace(":", "").replace("T", "_") + ".patch")
	var out := PackedStringArray()
	for a: Dictionary in plan.actions:
		if a.action != ACT_EDITED and a.action != ACT_REMOVE_EDITED:
			continue
		var abs := project_root.path_join(String(a.path))
		var src_abs := String(source.dir).path_join(String(a.src)) if String(a.src) != "" else ""
		var diff := ""
		if src_abs != "":
			var res := git(["diff", "--no-index", "--no-color", src_abs, abs])
			diff = String(res.out)
		if diff == "":
			diff = "--- %s (edited in the project)\n%s" % [a.path, FileAccess.get_file_as_string(abs)]
		out.append("# %s\n%s\n" % [a.path, diff])
	var path := project_root.path_join(rel)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(out))
	return rel


static func _unzip(zip_path: String, out_dir: String) -> String:
	var z := ZIPReader.new()
	if z.open(zip_path) != OK:
		return "could not open %s" % zip_path
	for name in z.get_files():
		if name.ends_with("/"):
			continue
		var dst := out_dir.path_join(name)
		DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
		var f := FileAccess.open(dst, FileAccess.WRITE)
		if f == null:
			z.close()
			return "could not write %s" % dst
		f.store_buffer(z.read_file(name))
	z.close()
	return ""


static func _list_into(root: String, rel: String, out: PackedStringArray) -> void:
	var d := DirAccess.open(root.path_join(rel) if rel != "" else root)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		out.append(rel.path_join(f) if rel != "" else f)
	for sub in d.get_directories():
		if SKIP_DIRS.has(sub):
			continue
		_list_into(root, rel.path_join(sub) if rel != "" else sub, out)


## Fixed part of a glob: everything up to the last "/" before the first wildcard (the whole glob
## when it has none).
static func _glob_base(glob: String) -> String:
	var cut := -1
	for i in glob.length():
		if glob[i] == "*" or glob[i] == "?":
			cut = i
			break
	if cut == -1:
		return glob
	var slash := glob.left(cut).rfind("/")
	return glob.left(slash + 1) if slash != -1 else ""


## Glob -> RegEx: "**/" any folders (or none), "**" anything, "*" and "?" inside one folder.
static func _glob_regex(glob: String) -> RegEx:
	var out := "^"
	var i := 0
	while i < glob.length():
		var c := glob[i]
		if c == "*" and i + 1 < glob.length() and glob[i + 1] == "*":
			if i + 2 < glob.length() and glob[i + 2] == "/":
				out += "(?:.*/)?"
				i += 3
			else:
				out += ".*"
				i += 2
			continue
		if c == "*":
			out += "[^/]*"
		elif c == "?":
			out += "[^/]"
		elif ".+()^$|[]{}\\".contains(c):
			out += "\\" + c
		else:
			out += c
		i += 1
	return RegEx.create_from_string(out + "$")
