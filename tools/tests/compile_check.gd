extends SceneTree
## Loads every .gd under res:// (skipping .godot and tools) and fails on any that does not compile.
## Prints "RESULTADO: ok" or one "FALHA <path>" line per broken script (the QA runner reads those).

func _initialize() -> void:
	var bad := PackedStringArray()
	var count := 0
	for path in _scripts("res://"):
		count += 1
		var s := load(path) as Script
		if s == null or not s.can_instantiate() and not s.is_abstract():
			bad.append(path)
	for p in bad:
		print("FALHA %s" % p)
	print("RESULTADO: %s (%d scripts)" % ["ok" if bad.is_empty() else "%d com erro" % bad.size(), count])
	quit(0 if bad.is_empty() else 1)


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for d in DirAccess.get_directories_at(dir):
		if d.begins_with(".") or (dir == "res://" and d == "tools"):
			continue
		out.append_array(_scripts(dir.path_join(d)))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out
