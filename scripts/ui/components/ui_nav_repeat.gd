class_name UINavRepeat
extends RefCounted
## THE repeat clock of menu directions (docs/design-system.md, "Padrão de controle", R1 to R6): one
## for arrows, d-pad and stick, so the three behave the same. No node, no Input: the UIFocusCursor
## feeds it the held direction every frame and it says how many steps came out.
##   - Stick: on above ENGAGE, off only below RELEASE (no flicker at the edge); the stronger axis
##     wins and stays locked during a touch (a diagonal never turns into "10%").
##   - One touch = one step (the caller does it on `is_fresh()`), however many events the stick sent.
##   - Held: DELAY s, then RATE steps per second.
##   - Values only (slider / stepper): `multiplier` speeds up after ACCEL[i][0] s held, capped at
##     MAX_PART of the range per repeat (at least 1 step). Moving the focus never speeds up.

const ENGAGE := 0.5
const RELEASE := 0.3
const DELAY := 0.40
const RATE := 8.0
## [held seconds, steps per repeat].
const ACCEL := [[1.2, 2], [2.0, 4]]
const MAX_PART := 0.05

var _dir := Vector2i.ZERO
var _held := 0.0
var _next := 0.0
var _fresh := false


## The stick's direction from its axes, given the direction held until now (hysteresis + the axis
## locked while held). Vector2i.ZERO = none.
static func stick_dir(held: Vector2i, axis: Vector2) -> Vector2i:
	if held != Vector2i.ZERO:
		var v := axis.x if held.x != 0 else axis.y
		var s := float(held.x if held.x != 0 else held.y)
		if v * s >= RELEASE:
			return held  # Still pushed that way (same axis, same side).
	var ax := absf(axis.x)
	var ay := absf(axis.y)
	if maxf(ax, ay) < ENGAGE:
		return Vector2i.ZERO
	return Vector2i(int(signf(axis.x)), 0) if ax >= ay else Vector2i(0, int(signf(axis.y)))


## Feeds the direction held now (ZERO = nothing) and the frame time; returns the REPEATS that came
## out (the first touch is `is_fresh()`, not counted here).
func advance(dir: Vector2i, delta: float) -> int:
	if dir != _dir:
		_dir = dir
		_held = 0.0
		_next = DELAY
		_fresh = dir != Vector2i.ZERO
		return 0
	_fresh = false
	if dir == Vector2i.ZERO:
		return 0
	_held += delta
	var n := 0
	while _held >= _next - 0.000001:
		n += 1
		_next += 1.0 / RATE
	return n


## The last advance() started a new touch (a direction that was not held before).
func is_fresh() -> bool:
	return _fresh


## Seconds the current direction has been held.
func held_time() -> float:
	return _held


## The held direction now.
func direction() -> Vector2i:
	return _dir


## Steps per repeat for a value after `held` s, in a range of `steps_in_range` steps (R4).
static func multiplier(held: float, steps_in_range: float) -> int:
	var m := 1
	for a: Array in ACCEL:
		if held >= a[0]:
			m = a[1]
	var cap := maxi(1, int(floor(steps_in_range * MAX_PART)))
	return mini(m, cap)
