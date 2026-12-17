class_name DebugWindowCatalog
extends Resource
## The list of debug windows (docs/arquitetura.md, rule 66). A new window = one entry here; nobody
## edits the menu bar nor the kit to get one. The project's list is data/debug/windows.tres.

const DEFAULT_PATH := "res://data/debug/windows.tres"

@export var entries: Array[DebugWindowEntry] = []


## The entry with this id (null when missing).
func find(id: StringName) -> DebugWindowEntry:
	for e: DebugWindowEntry in entries:
		if e and e.id == id:
			return e
	return null


## Category names in bar order (a category's order is its smallest window order).
func categories() -> PackedStringArray:
	var first := {}
	for e: DebugWindowEntry in entries:
		if e and (not first.has(e.category) or e.order < int(first[e.category])):
			first[e.category] = e.order
	var names: Array = first.keys()
	names.sort_custom(func(a: String, b: String) -> bool:
		return first[a] < first[b] if first[a] != first[b] else a < b)
	return PackedStringArray(names)


## The windows of one category, in order.
func in_category(category: String) -> Array[DebugWindowEntry]:
	var out: Array[DebugWindowEntry] = []
	for e: DebugWindowEntry in entries:
		if e and e.category == category:
			out.append(e)
	out.sort_custom(func(a: DebugWindowEntry, b: DebugWindowEntry) -> bool: return a.order < b.order)
	return out


## Problems of the list (empty = fine): missing or repeated ids, entries without category / title.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	for i in entries.size():
		var e := entries[i]
		if e == null:
			out.append("entry %d is empty" % i)
			continue
		if e.id == &"":
			out.append("entry %d has no id" % i)
		elif seen.has(e.id):
			out.append("id '%s' is repeated" % e.id)
		seen[e.id] = true
		if e.category == "" or e.title == "":
			out.append("'%s' needs a category and a title" % e.id)
	return out
