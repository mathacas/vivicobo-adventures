class_name TimeFlow
extends RefCounted
## The flow of game time (docs/arquitetura.md, rules 44 and 70): the ONLY writer of the tree's
## pause, `Engine.time_scale` and `Engine.physics_ticks_per_second`. Static, no autoload (finds the
## tree through Engine.get_main_loop()).
## Pause by REASON: the tree is paused while any reason holds it.
##   TimeFlow.hold(&"screen") / TimeFlow.release(&"screen")
## Real speed: the physics ticks change together with time_scale, so every physics tick is still
## 1 / BASE_TICKS of game time (the game moves by tick: charts, animation, party); only fewer (or
## more) ticks arrive per real second. Requests multiply.
##   TimeFlow.set_speed(&"debug", 0.5)   # 30 ticks/s, time_scale 0.5, delta 1/60
## One step: `await TimeFlow.step(&"debug")` lets exactly one physics tick through while the pause
## is held by that reason alone, then holds again.
## Nothing is saved: starts at 1x and free.

const MIN_SPEED := 0.05
const MAX_SPEED := 8.0

## The project's physics ticks per second (read once): the truth of a tick's length. Nobody else
## reads Engine.physics_ticks_per_second for time math.
static var BASE_TICKS: int = maxi(1, int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)))

static var _holds := {}  # reason -> true
static var _speeds := {}  # reason -> factor


## Pauses the tree for `reason` (holding twice = once).
static func hold(reason: StringName) -> void:
	_holds[reason] = true
	_apply_pause()


## Lets go of `reason`; the tree runs when no reason is left.
static func release(reason: StringName) -> void:
	_holds.erase(reason)
	_apply_pause()


## Held by `reason` (empty = by anyone).
static func is_held(reason := &"") -> bool:
	return not _holds.is_empty() if reason == &"" else _holds.has(reason)


static func reasons() -> Array[StringName]:
	var out: Array[StringName] = []
	for r: StringName in _holds:
		out.append(r)
	return out


## Speed request of `reason` (clamped to MIN_SPEED..MAX_SPEED). 1.0 = no request.
static func set_speed(reason: StringName, factor: float) -> void:
	_speeds[reason] = clampf(factor, MIN_SPEED, MAX_SPEED)
	_apply_speed()


static func clear_speed(reason: StringName) -> void:
	_speeds.erase(reason)
	_apply_speed()


## The speed in force (the product of the requests, clamped).
static func speed() -> float:
	var v := 1.0
	for r: StringName in _speeds:
		v *= float(_speeds[r])
	return clampf(v, MIN_SPEED, MAX_SPEED)


## Lets exactly `ticks` physics ticks run, then holds again. Only when the pause is held by
## `reason` alone (another reason holding = nothing happens, returns false). Counts by the tree's
## `physics_frame` (emitted before the nodes of a tick run): the tick after the last is stopped
## at its start.
static func step(reason: StringName, ticks := 1) -> bool:
	var tree := _tree()
	if tree == null or ticks < 1 or _holds.size() != 1 or not _holds.has(reason):
		return false
	_holds.erase(reason)
	_apply_pause()
	for i in ticks:
		await tree.physics_frame
	await tree.physics_frame
	# Something else may have held or let go meanwhile: just put our reason back.
	_holds[reason] = true
	_apply_pause()
	return true


## Back to factory (tests): no reasons, 1x.
static func reset() -> void:
	_holds.clear()
	_speeds.clear()
	_apply_pause()
	_apply_speed()


static func _apply_pause() -> void:
	var tree := _tree()
	if tree:
		tree.paused = not _holds.is_empty()


static func _apply_speed() -> void:
	var ticks := maxi(1, roundi(BASE_TICKS * speed()))
	Engine.physics_ticks_per_second = ticks
	Engine.time_scale = float(ticks) / BASE_TICKS


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree
