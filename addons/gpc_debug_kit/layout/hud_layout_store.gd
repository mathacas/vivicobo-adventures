class_name HudLayoutStore
extends RefCounted
## Owner of data/debug/hud_layout.cfg (docs/arquitetura.md, rule 67): the layout of every HUD piece
## with a `LayoutTunable` (stored = true), one section per piece id, keys = the field names.
## Lives in `DebugKit.layout`, also in release (the loader never depends on the menu).
## Factory = the scene values, read when the piece registers, BEFORE the file is applied (like the
## DoorwayLayout). Only applies in game, never in the editor.
## `settings` is the SavedSettings of the file (rule 52): flat "id/field" keys of the registered
## stored pieces. Default = the scene values; Revert = the last Save.
##   DebugKit.layout.pieces()          # the HUD Layout window lists them
##   DebugKit.layout.settings.save()   # the window's Save

## A piece came in or left (the HUD Layout tree rebuilds).
signal pieces_changed
## The safe margin changed (notify_safe_changed); every registered piece also gets placement_changed.
signal safe_changed

const DEFAULT_PATH := "res://data/debug/hud_layout.cfg"

## The file (tests point it somewhere else before any piece registers).
var path := DEFAULT_PATH
var settings: SavedSettings

var _pieces := {}  # id -> LayoutTunable
var _order: Array[StringName] = []  # registration order (the tree keeps it)
var _factory := {}  # id -> {field: value} read from the scene
var _parked := {}  # id -> {node: instance id, snap: its saved keys} of a piece that left the tree


func _init(file_path := DEFAULT_PATH) -> void:
	path = file_path
	settings = SavedSettings.new(_saved_values, _apply_saved, _persist, _factory_values)
	settings.mark_saved({})


## Adds a piece: keeps its scene values as factory, then applies its section of the file
## (stored pieces only). A repeated id is refused with a warning (hud_layout_check fails on it).
## The same node coming back into the tree (reparented) keeps its current values and its saved
## snapshot: nothing it had unsaved is lost or taken as saved.
func register(t: LayoutTunable) -> bool:
	if t == null or t.id == &"":
		push_warning("LayoutTunable without id on %s" % (t.get_path() if t else "?"))
		return false
	var old: LayoutTunable = _pieces.get(t.id)
	if old == t:
		return true
	if old and is_instance_valid(old):
		push_warning("LayoutTunable id '%s' is repeated (%s)" % [t.id, t.get_path()])
		return false
	_pieces[t.id] = t
	if not _order.has(t.id):
		_order.append(t.id)
	if not t.placement_changed.is_connected(touched):
		t.placement_changed.connect(touched)
	var parked: Dictionary = _parked.get(t.id, {})
	_parked.erase(t.id)
	if parked.get("node") == t.get_instance_id():
		if t.stored:
			var back := settings.saved_values()
			back.merge(parked.get("snap", {}), true)
			settings.mark_saved(back)
		pieces_changed.emit()
		return true
	_factory[t.id] = t.read()
	if t.stored:
		var cfg := ConfigFile.new()
		var section := String(t.id)
		if cfg.load(path) == OK and cfg.has_section(section):
			var d := {}
			for k: String in cfg.get_section_keys(section):
				d[k] = cfg.get_value(section, k)
			t.write(d)
		# The snapshot gets what is on disk for this piece (the scene values when it has no section).
		var snap := settings.saved_values()
		snap.merge(_flat(t.id, t.read()), true)
		settings.mark_saved(snap)
	pieces_changed.emit()
	return true


## Takes a piece out (it left the tree). Its keys leave the snapshot (parked, in case the same node
## comes back).
func unregister(t: LayoutTunable) -> void:
	if t == null or _pieces.get(t.id) != t:
		return
	_pieces.erase(t.id)
	_order.erase(t.id)
	if t.placement_changed.is_connected(touched):
		t.placement_changed.disconnect(touched)
	var snap := settings.saved_values()
	var mine := {}
	for k: String in snap.keys():
		if k.begins_with(String(t.id) + "/"):
			mine[k] = snap[k]
			snap.erase(k)
	_parked[t.id] = {"node": t.get_instance_id(), "snap": mine}
	settings.mark_saved(snap)
	pieces_changed.emit()


## The registered pieces: by `order`, then in registration order.
func pieces() -> Array[LayoutTunable]:
	var out: Array[LayoutTunable] = []
	for id: StringName in _order:
		var t: LayoutTunable = _pieces.get(id)
		if t and is_instance_valid(t):
			out.append(t)
	var reg := {}
	for i in out.size():
		reg[out[i]] = i
	out.sort_custom(func(a: LayoutTunable, b: LayoutTunable) -> bool:
		return a.order < b.order if a.order != b.order else reg[a] < reg[b])
	return out


## Turns off every piece's layout preview (`except` stays): one preview at a time; the window
## closing or leaving calls it. Never touches the saved values nor dirty.
func stop_previews(except: LayoutTunable = null) -> void:
	for t: LayoutTunable in pieces():
		if t != except and t.preview_on:
			t.set_preview(false)


## The safe margin changed (its owner writes UIPalette.safe_margin, then calls this): every piece
## that respects it places again.
func notify_safe_changed() -> void:
	safe_changed.emit()
	for t: LayoutTunable in pieces():
		t.placement_changed.emit()


## The piece with this id (null when not registered).
func piece(id: StringName) -> LayoutTunable:
	var t: LayoutTunable = _pieces.get(id)
	return t if t and is_instance_valid(t) else null


## The scene values of a piece (a copy; {} when not registered).
func factory_of(id: StringName) -> Dictionary:
	return (_factory.get(id, {}) as Dictionary).duplicate()


## A field of a stored piece changed (the window calls it): the bar follows dirty.
func touched() -> void:
	settings.refresh()


# ---------- SavedSettings callables (methods, never lambdas: rule 52) ----------

func _saved_values() -> Dictionary:
	var d := {}
	for t: LayoutTunable in pieces():
		if t.stored:
			d.merge(_flat(t.id, t.read()), true)
	return d


func _factory_values() -> Dictionary:
	var d := {}
	for t: LayoutTunable in pieces():
		if t.stored:
			d.merge(_flat(t.id, _factory.get(t.id, {})), true)
	return d


func _apply_saved(d: Dictionary) -> void:
	var by_piece := {}
	for k: String in d:
		var slash := k.find("/")
		if slash <= 0:
			continue
		var id := k.substr(0, slash)
		if not by_piece.has(id):
			by_piece[id] = {}
		by_piece[id][k.substr(slash + 1)] = d[k]
	for id: String in by_piece:
		var t := piece(StringName(id))
		if t and t.stored:
			t.write(by_piece[id])


## Writes the sections of the registered stored pieces; sections of pieces not on screen now stay.
func _persist() -> Error:
	var cfg := ConfigFile.new()
	cfg.load(path)
	for t: LayoutTunable in pieces():
		if not t.stored:
			continue
		var values := t.read()
		for k: String in values:
			cfg.set_value(String(t.id), k, values[k])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return cfg.save(path)


static func _flat(id: StringName, values: Dictionary) -> Dictionary:
	var d := {}
	for k: String in values:
		d[String(id) + "/" + k] = values[k]
	return d
