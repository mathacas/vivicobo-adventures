@tool
class_name UIReveal
extends Node
## Plays a UIMotion on its parent Control (rule 53, docs/arquitetura.md). Child of the Control
## that moves. Only `offset_transform_position` changes (the layout rect never does), always in
## whole pixels, on a real-time clock (ignores Engine.time_scale and the tree's pause).
## The owner of the visibility (UIModal, UIScreen, the HUD) calls `play_in()` / `play_out()`;
## this answers up with `finished(shown)`. Nobody awaits it: logic never waits for a motion.
## Way out = "ghost": no mouse, no focus, then hidden (or freed with `free_after_out`).
## `UISettings.motion_scale`: 1 = normal, 0 = instant (the call itself ends it).

## The motion (a preset from assets/ui/motion/, or your own).
@export var motion: UIMotion:
	set(value):
		motion = value
		_preview()
## Frees the parent when the way out ends (else it is only hidden).
@export var free_after_out := false
## Editor only: shows the way in at this point (0 = start, 1 = in place) to tune by hand.
@export_range(0.0, 1.0, 0.01) var preview_t := 1.0:
	set(value):
		preview_t = value
		_preview()

## The way in or out ended (`shown` = it is in place now).
signal finished(shown: bool)

## In place (or coming in) = true; leaving or gone = false.
var shown := true
## Along-the-axis pixels now (0 = in place).
var px := 0
var _phase := Phase.IDLE
var _t0 := 0
var _start := 0.0
var _travel := -1

enum Phase { IDLE, IN, OUT }


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	set_process(false)
	_preview()


## Whether a way in or out is running.
func is_busy() -> bool:
	return _phase != Phase.IDLE


## Comes in (from wherever it is: a way out in the middle turns around without a jump).
func play_in() -> void:
	var c := _target()
	if c == null or motion == null:
		snap(true)
		return
	_set_ghost(c, false)
	c.visible = true
	shown = true
	if _phase == Phase.IDLE and px == 0:
		# From off the screen; the exact travel is measured once the layout is sorted.
		_travel = -1
		px = _far(c)
	_start = px
	_begin(Phase.IN)


## Goes out (the ghost: no input; hidden / freed at the end).
func play_out() -> void:
	var c := _target()
	if c == null or motion == null or not c.visible:
		snap(false)
		return
	shown = false
	_set_ghost(c, true)
	if _travel < 0:
		_travel = motion.travel(_rect(c), _area(c))
	_start = px
	_begin(Phase.OUT)


## Jumps to the end at once: in place (`on`) or gone.
func snap(on: bool) -> void:
	var c := _target()
	shown = on
	_phase = Phase.IDLE
	set_process(false)
	px = 0
	if c:
		_apply(c)
		_set_ghost(c, not on)
		if on:
			c.visible = true
		else:
			_gone(c)
	finished.emit(on)


func _begin(phase: Phase) -> void:
	if _scale() <= 0.0:
		snap(phase == Phase.IN)
		return
	_phase = phase
	_t0 = Time.get_ticks_usec()
	set_process(true)
	_apply(_target())


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		set_process(false)
		return
	var c := _target()
	if c == null:
		return
	if _travel < 0:
		_travel = motion.travel(_rect(c), _area(c))
		if _phase == Phase.IN and _start > _travel:
			_start = _travel
	var t := (Time.get_ticks_usec() - _t0) / 1000000.0 / _scale()
	if _phase == Phase.IN:
		t -= motion.delay
		if t <= 0.0:
			px = roundi(_start)
		else:
			px = motion.in_px(t, _start)
		if t >= motion.in_duration():
			_phase = Phase.IDLE
			px = 0
	elif _phase == Phase.OUT:
		px = motion.out_px(t, _start, _travel)
		if t >= motion.time_out:
			_phase = Phase.IDLE
	_apply(c)
	if _phase == Phase.IDLE:
		set_process(false)
		if not shown:
			px = 0
			_gone(c)
		finished.emit(shown)


func _apply(c: Control) -> void:
	if c == null or motion == null:
		return
	c.offset_transform_enabled = true
	c.offset_transform_position = Vector2(motion.direction() * px)


func _gone(c: Control) -> void:
	if free_after_out:
		c.queue_free()
	else:
		c.visible = false
		_apply(c)


## The ghost: no mouse on the whole tree and its focus let go.
func _set_ghost(c: Control, on: bool) -> void:
	c.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if on else Control.MOUSE_BEHAVIOR_INHERITED
	c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if on else Control.FOCUS_BEHAVIOR_INHERITED
	if on and c.is_inside_tree():
		var f := c.get_viewport().gui_get_focus_owner()
		if f and (f == c or c.is_ancestor_of(f)):
			f.release_focus()


## Surely off the screen before the layout is known (the larger side of the area).
func _far(c: Control) -> int:
	if motion.from == UIMotion.From.IN_PLACE or motion.distance > 0:
		return motion.distance
	var a := _area(c)
	return ceili(maxf(a.x, a.y))


func _rect(c: Control) -> Rect2:
	return c.get_global_rect()


## The CanvasLayer's base area (640x360), not the window.
func _area(c: Control) -> Vector2:
	return c.get_viewport_rect().size if c.is_inside_tree() else Vector2(640, 360)


func _target() -> Control:
	return get_parent() as Control


static func _scale() -> float:
	return maxf(UISettings.current().motion_scale, 0.0)


func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree() or motion == null:
		return
	var c := _target()
	if c == null:
		return
	var t := preview_t * motion.in_duration()
	px = 0 if preview_t >= 1.0 else motion.in_px(t, motion.travel(_rect(c), _area(c)))
	_apply(c)
