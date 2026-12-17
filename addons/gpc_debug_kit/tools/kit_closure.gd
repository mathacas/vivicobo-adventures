@tool
extends RefCounted
## Dependency closure of the debug kit (planos/ferramentas-gpc.md 2.1): every file the kit needs to
## run in another project = addons/gpc_debug_kit/ + what it cites + what those cite, and so on.
## One owner: the exporter (DK5) and tests/kit_closure_check.gd (gpc-tools) both call closure().
##
## Follows, from each file:
## - .gd: global classes (class_name) and autoloads named in the code (comments and strings skipped),
##   and every "res://..." / "uid://..." string (preload, load, const paths);
## - .tscn / .tres / .gdshader / .gdshaderinc: every "res://..." / "uid://..." string (ext_resource,
##   include, paths in properties); a uid that resolves is followed like its path.
## Takes along each file's .uid and .import (sidecars). Never follows the project's own data
## (PROJECT_DATA: each project has its own catalog and layout) nor hidden paths (res://.git...).
## Paths built at run time (path_join, "%s") are not seen.
##
## Usage (no class_name on purpose, so it works before an --import):
##   var Closure = load("res://addons/gpc_debug_kit/tools/kit_closure.gd")
##   var c: Dictionary = Closure.closure()

const KIT_DIR := "res://addons/gpc_debug_kit/"
## The project's own data: noted (field "data") but never followed nor exported.
const PROJECT_DATA: Array[String] = ["res://data/debug/"]
## Files read as text to find what they cite. Anything else is a leaf (image, font, sound...).
const TEXT_EXTS: Array[String] = ["gd", "tscn", "tres", "gdshader", "gdshaderinc"]
const SIDECARS: Array[String] = [".uid", ".import"]


## The closure starting at `roots` (empty = every file of addons/gpc_debug_kit/). Returns:
## - files: Array[String], sorted (res:// paths, no sidecars);
## - sidecars: Array[String], the .uid / .import of those files;
## - via: {file: the file that first pulled it ("" = a root)};
## - refs: {file: Array[String] of what it cites (files only)};
## - autoloads: {name: Array[String] of the files that name it};
## - data: {project data path: Array[String] of the files that cite it};
## - missing: {cited path: the file that cites it} (strings that are not a file nor a folder).
static func closure(roots: Array[String] = []) -> Dictionary:
	if roots.is_empty():
		roots = files_under(KIT_DIR)
	var classes: Dictionary = {}
	for c: Dictionary in ProjectSettings.get_global_class_list():
		classes[String(c["class"])] = String(c["path"])
	var autoload_paths: Dictionary = autoloads()
	var via: Dictionary = {}
	var refs: Dictionary = {}
	var cited_autoloads: Dictionary = {}
	var data: Dictionary = {}
	var missing: Dictionary = {}
	var queue: Array[String] = []
	for r: String in roots:
		if not via.has(r):
			via[r] = ""
			queue.append(r)
	var re_word := RegEx.create_from_string("\\b[A-Z]\\w*\\b")
	while not queue.is_empty():
		var file: String = queue.pop_front()
		var deps: Array[String] = []
		if file.get_extension() in TEXT_EXTS:
			var text: String = FileAccess.get_file_as_string(file)
			var strings: PackedStringArray
			if file.get_extension() == "gd":
				var parts: Array = _split_gd(text)
				strings = parts[1]
				var seen: Dictionary = {}
				for m: RegExMatch in re_word.search_all(parts[0]):
					var word: String = m.get_string()
					if seen.has(word):
						continue
					seen[word] = true
					if autoload_paths.has(word):
						if not cited_autoloads.has(word):
							cited_autoloads[word] = []
						cited_autoloads[word].append(file)
						deps.append(autoload_paths[word])
					elif classes.has(word) and classes[word] != file:
						deps.append(classes[word])
			else:
				strings = _literals(text)
			for s: String in strings:
				var target: String = _resolve(s)
				if target == "":
					continue
				if PROJECT_DATA.any(func(d: String) -> bool: return target.begins_with(d)):
					if not data.has(target):
						data[target] = []
					data[target].append(file)
				elif FileAccess.file_exists(target):
					deps.append(target)
				elif not DirAccess.dir_exists_absolute(target) and not missing.has(target) and not "%" in target:
					missing[target] = file
		var unique: Array[String] = []
		for d: String in deps:
			if d != file and not d in unique:
				unique.append(d)
		refs[file] = unique
		for d: String in unique:
			if not via.has(d):
				via[d] = file
				queue.append(d)
	var files: Array[String] = []
	for f: String in via:
		files.append(f)
	files.sort()
	var sidecars: Array[String] = []
	for f: String in files:
		for ext: String in SIDECARS:
			if FileAccess.file_exists(f + ext):
				sidecars.append(f + ext)
	return {"files": files, "sidecars": sidecars, "via": via, "refs": refs,
			"autoloads": cited_autoloads, "data": data, "missing": missing}


## The chain that pulled `file` into the closure, from the root: [root, ..., file].
static func chain(c: Dictionary, file: String) -> Array[String]:
	var r: Array[String] = [file]
	var via: Dictionary = c.get("via", {})
	while str(via.get(r[0], "")) != "" and r.size() < 64:
		r.push_front(str(via[r[0]]))
	return r


## The project's autoloads: name -> script/scene path.
static func autoloads() -> Dictionary:
	var r: Dictionary = {}
	for prop: Dictionary in ProjectSettings.get_property_list():
		var n: String = prop["name"]
		if n.begins_with("autoload/"):
			var p: String = _resolve(str(ProjectSettings.get_setting(n)).trim_prefix("*"))
			if p != "":
				r[n.trim_prefix("autoload/")] = p
	return r


## Every file under `dir` (recursive, hidden folders and sidecars skipped), sorted.
static func files_under(dir: String) -> Array[String]:
	var r: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return r
	for sub: String in d.get_directories():
		if not sub.begins_with("."):
			r.append_array(files_under(dir.path_join(sub)))
	for f: String in d.get_files():
		if not f.get_extension() in ["uid", "import"]:
			r.append(dir.path_join(f))
	r.sort()
	return r


## A cited string -> the res:// path it points to ("" = not a project path, hidden, or a uid that
## does not resolve). Drops a "::sub_resource" tail.
static func _resolve(s: String) -> String:
	var p: String = s.get_slice("::", 0)
	if p.begins_with("uid://"):
		var id: int = ResourceUID.text_to_id(p)
		if id == ResourceUID.INVALID_ID or not ResourceUID.has_id(id):
			return ""
		p = ResourceUID.get_id_path(id)
	if not p.begins_with("res://") or p.trim_prefix("res://").begins_with(".") or p == "res://":
		return ""
	return p.simplify_path() if p.length() > 6 else ""


## Every "res://..." / "uid://..." between quotes in a text resource or shader.
static func _literals(text: String) -> PackedStringArray:
	var r := PackedStringArray()
	for m: RegExMatch in RegEx.create_from_string("\"((res|uid)://[^\"]*)\"").search_all(text):
		r.append(m.get_string(1))
	return r


## GDScript text -> [code without comments and strings, PackedStringArray of the res:// / uid:// strings].
static func _split_gd(text: String) -> Array:
	var re := RegEx.create_from_string("#[^\\n]*|\"\"\"[\\s\\S]*?\"\"\"|\"(?:\\\\.|[^\"\\\\\\n])*\"|'(?:\\\\.|[^'\\\\\\n])*'")
	var code := PackedStringArray()
	var strings := PackedStringArray()
	var at: int = 0
	for m: RegExMatch in re.search_all(text):
		code.append(text.substr(at, m.get_start() - at))
		code.append(" ")
		at = m.get_end()
		var tok: String = m.get_string()
		if tok.begins_with("#"):
			continue
		var inner: String = tok.substr(1, tok.length() - 2)
		if inner.begins_with("res://") or inner.begins_with("uid://"):
			strings.append(inner)
	code.append(text.substr(at))
	return ["".join(code), strings]
