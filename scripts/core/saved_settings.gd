class_name SavedSettings
extends RefCounted
## The snapshot of a tool's last Save, and whether the values changed since (`dirty`).
## docs/arquitetura.md rule 52: ONE per saved file, created by the code that already reads and
## writes that file (PostFx for post_fx.cfg, FxWind for wind_fx.cfg, CosmicFx for the current
## preset). Panels never keep their own copy nor compute dirty: they `bind()` their bar here.
##
## The owner hands over four Callables (methods, not lambdas: a lambda holds its RefCounted
## owner and the two would keep each other alive):
##   read() -> Dictionary   what a Save would write, flat "section/key" keys, without the keys
##                          that are never saved (e.g. "Show area"). Same key list as persist().
##   write(d: Dictionary)   applies the values WITHOUT saving (keys missing in d stay as they are).
##   persist() -> Error     writes to disk the usual way (FxConfig.save, ResourceSaver...).
##   factory() -> Dictionary  optional: the factory values (code defaults under
##                          data/fx/factory/<file>). No factory = no Default button.
##
##   settings = SavedSettings.new(_saved_values, _apply_saved, save_settings, _factory_values)
##   settings.signer = _sign_factory     # Enables "Make default" (sign_factory).
##   settings.mark_saved()               # After loading ({} when there was no file yet).
##   changed.connect(settings.refresh)
##
## dirty is a value comparison (Dictionary ==), never "someone touched it": changing a value and
## changing it back clears it.

## dirty went on or off (after refresh / mark_saved / save / revert / to_factory).
signal dirty_changed(on: bool)

## Values differ from the last Save. Updated once per frame by refresh(); is_dirty() is the
## immediate answer.
var dirty := false:
	set(v):
		if v == dirty:
			return
		dirty = v
		dirty_changed.emit(v)
## "Make default": signer(saved: Dictionary) -> Error writes the factory copy (the owner knows
## where: FxConfig.save_factory for a data/fx file). Not set = this file can't be signed.
var signer: Callable

var _read: Callable
var _write: Callable
var _persist: Callable
var _factory: Callable
var _saved := {}
var _refresh_queued := false
var _bars: Array[Object] = []  # The bars bind() wired (they follow dirty).


func _init(read: Callable, write: Callable, persist: Callable, factory := Callable()) -> void:
	_read = read
	_write = write
	_persist = persist
	_factory = factory
	dirty_changed.connect(_on_dirty_for_bars)


## There are factory values (the bar shows Default).
func has_factory() -> bool:
	return _factory.is_valid()


## The factory values (a copy; {} without a factory). Panels read it to mark the fields that
## differ from it ("changed from the official", UIFxBlock.set_changed); never to write.
func factory_values() -> Dictionary:
	var d: Variant = _factory.call() if has_factory() else {}
	return (d as Dictionary).duplicate(true) if d is Dictionary else {}


## "Make default" may run: signable file, running from the project, nothing unsaved.
func can_sign() -> bool:
	return _signable() and not is_dirty()


## The values as of the last Save (a copy).
func saved_values() -> Dictionary:
	return _saved.duplicate(true)


## Takes the snapshot of what is on disk now. Call after loading; pass {} when the file didn't
## exist yet (empty snapshot = dirty on, so the first Save is possible).
func mark_saved(snapshot: Variant = null) -> void:
	_saved = (snapshot as Dictionary if snapshot is Dictionary else _values()).duplicate(true)
	dirty = is_dirty()


## Immediate comparison with the last Save.
func is_dirty() -> bool:
	return _values() != _saved


## The owner calls this on its own `changed`: many changes in one frame compare once.
func refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh_now.call_deferred()


## Writes to disk; OK = the current values become the snapshot.
func save() -> Error:
	var err: Error = _persist.call()
	if err == OK:
		mark_saved()
	return err


## Nothing saved yet (no file): back to the factory values, which is what an empty file loads.
func revert() -> void:
	if _saved.is_empty():
		to_factory()
		return
	_write.call(_saved.duplicate(true))
	dirty = is_dirty()


## Puts the factory values on screen WITHOUT saving (Revert undoes it, Save keeps it).
## keys: only these (the panel's tab / page); empty = all.
func to_factory(keys: Array = []) -> void:
	if not has_factory():
		return
	var factory: Dictionary = _factory.call()
	var d := _values()
	for k: String in factory:
		if keys.is_empty() or keys.has(k):
			d[k] = factory[k]
	_write.call(d)
	dirty = is_dirty()


## "Make default": hands the SAVED values to the signer (data/fx/factory/<file>). Only from the
## project (ERR_UNAVAILABLE outside) and only with nothing unsaved (ERR_BUSY: "Save first").
func sign_factory() -> Error:
	if not _signable():
		return ERR_UNAVAILABLE
	if is_dirty():
		return ERR_BUSY
	return signer.call(_saved.duplicate(true))


## Wires a save bar (UISaveBar / UIPresetBar: dirty, has_default, can_sign, show_result(err, kind) with a
## KIND (&"saved", &"signed", &"sign_dirty", &"sign_failed"; the bar picks the words) and the
## *_requested signals). The only place that knows both the bar and the data. A bar that lacks a
## signal or property is skipped there (older bars keep working).
## sign: this panel shows "Make default" (opt-in per panel; needs a signer and the project).
## own_default: the panel answers default_requested itself (only its page goes to the factory);
## off = Default puts the whole file on the factory values.
func bind(bar: Object, sign := false, own_default := false) -> void:
	_bar_set(bar, &"has_default", has_factory())
	_bar_set(bar, &"can_sign", sign and _signable())
	_bar_set(bar, &"dirty", is_dirty())
	_bar_connect(bar, &"save_requested", _on_bar_save.bind(bar))
	_bar_connect(bar, &"revert_requested", revert)
	if not own_default:
		_bar_connect(bar, &"default_requested", to_factory.bind([]))
	_bar_connect(bar, &"sign_requested", _on_bar_sign.bind(bar))
	if not _bars.has(bar):
		_bars.append(bar)


func _values() -> Dictionary:
	var d: Variant = _read.call()
	return d if d is Dictionary else {}


func _refresh_now() -> void:
	_refresh_queued = false
	dirty = is_dirty()


## save() and the result on the bar ("ok" + snackbar). For a save the bar didn't ask for itself
## (a preset panel's New writes the new preset right away).
func save_to(bar: Object) -> Error:
	var err := save()
	if bar.has_method(&"show_result"):
		bar.call(&"show_result", err, &"saved")  # The bar picks the words (core has no tool text).
	return err


func _on_bar_save(bar: Object) -> void:
	save_to(bar)


func _on_bar_sign(bar: Object) -> void:
	sign_to(bar)


## sign_factory() and the result on the bar. For a Make default the bar didn't wire here itself:
## a group panel answering the Make default of the member on screen (rule 52 extension).
func sign_to(bar: Object) -> Error:
	var err := sign_factory()
	if bar.has_method(&"show_result"):
		bar.call(&"show_result", err, &"signed" if err == OK else (&"sign_dirty" if err == ERR_BUSY else &"sign_failed"))
	return err


## Every bound bar follows dirty (one connection: bound Callables of one method compare equal, so
## a second bar would never get its own).
func _on_dirty_for_bars(on: bool) -> void:
	for i in range(_bars.size() - 1, -1, -1):
		if not is_instance_valid(_bars[i]):
			_bars.remove_at(i)
	for bar in _bars:
		_bar_set(bar, &"dirty", on)


func _bar_set(bar: Object, prop: StringName, v: Variant) -> void:
	for p: Dictionary in bar.get_property_list():
		if p.name == prop:
			bar.set(prop, v)
			return


## Signal arguments are dropped (UIPresetBar.save_requested carries the preset id).
func _bar_connect(bar: Object, sig: StringName, c: Callable) -> void:
	if not bar.has_signal(sig):
		return
	for s: Dictionary in bar.get_signal_list():
		if s.name == sig and s.args.size() > 0:
			c = c.unbind(s.args.size())
	if not bar.is_connected(sig, c):
		bar.connect(sig, c)


## A signer and running from the project (an exported game never rewrites its factory files).
func _signable() -> bool:
	return signer.is_valid() and OS.has_feature("editor")
