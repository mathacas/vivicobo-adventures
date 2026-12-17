class_name SavedGroup
extends RefCounted
## ONE save bar over several saved files (docs/arquitetura.md rule 52, "Painel que grava vários
## arquivos"): the panel creates it with the SavedSettings of the files' OWNERS and binds its bar
## here. It keeps no snapshot and no value: it only adds them up.
##   dirty = some member is dirty. save() / revert() act only on the DIRTY members (a clean file
##   is never rewritten); save() tries them all and returns the first error.
##   Default is the panel's: it listens to the bar's default_requested and calls to_factory(keys)
##   on the members on screen only. No Make default here (sign in the file's own panel).
## A member may also be bound to another bar at the same time (its dirty is the same in both).

signal dirty_changed(on: bool)

var members: Array[SavedSettings] = []
var _bar: UISaveBar  # The bar bound here (one at a time) and what was connected to it.
var _on_save: Callable
var _on_dirty: Callable
var dirty := false:
	set(v):
		if v == dirty:
			return
		dirty = v
		dirty_changed.emit(v)


func _init(settings: Array) -> void:
	for s in settings:
		if s is SavedSettings and not members.has(s):
			members.append(s)
			(s as SavedSettings).dirty_changed.connect(_on_member_dirty)
	dirty = is_dirty()


func is_dirty() -> bool:
	return members.any(func(m: SavedSettings) -> bool: return m.is_dirty())


## Every member compares again (once per frame each): call after editing values.
func refresh() -> void:
	for m in members:
		m.refresh()


## Saves the dirty members; the first error (OK when all saved).
func save() -> Error:
	var first := OK
	for m in members:
		if m.is_dirty():
			var err := m.save()
			if err != OK and first == OK:
				first = err
	dirty = is_dirty()
	return first


## The dirty members back to their last Save.
func revert() -> void:
	for m in members:
		if m.is_dirty():
			m.revert()
	dirty = is_dirty()


## Wires a save bar: dirty, Save, Revert. Default stays with the panel (has_default on: the panel
## connects default_requested); no Make default. Binding again (same or another bar) first
## unbinds: one Save never writes twice.
func bind(bar: UISaveBar) -> void:
	unbind()
	_bar = bar
	bar.has_default = true
	bar.can_sign = false
	bar.dirty = is_dirty()
	_on_save = func() -> void: bar.show_result(save(), &"saved")
	_on_dirty = func(on: bool) -> void:
		if is_instance_valid(bar):
			bar.dirty = on
	bar.save_requested.connect(_on_save)
	bar.revert_requested.connect(revert)
	dirty_changed.connect(_on_dirty)


## Lets go of the bound bar (a panel that remakes its group calls it on the old one).
func unbind() -> void:
	if _bar == null:
		return
	if is_instance_valid(_bar):
		if _bar.save_requested.is_connected(_on_save):
			_bar.save_requested.disconnect(_on_save)
		if _bar.revert_requested.is_connected(revert):
			_bar.revert_requested.disconnect(revert)
	if dirty_changed.is_connected(_on_dirty):
		dirty_changed.disconnect(_on_dirty)
	_bar = null


func _on_member_dirty(_on: bool) -> void:
	dirty = is_dirty()

