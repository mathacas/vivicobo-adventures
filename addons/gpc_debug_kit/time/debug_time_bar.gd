class_name DebugTimeBar
extends Node
## The Debug Kit's time bar, logic side (docs/arquitetura.md, rules 66 and 70): pause / run,
## one physics tick forward while paused, and speed 0.25x / 0.5x / 1x / 2x. It only asks TimeFlow
## with the reason &"debug"; it never writes the pause nor time_scale. Lives in DebugKit.time
## (debug builds only). The view (buttons, exclusive speed choice, the PAUSED / 0.5x badge) is a DS
## piece that calls this node and follows `changed`.
## Keys (while `keys_on`, never while a text field has focus): Ctrl+P pause / run, "." one tick.
## Nothing is saved: leaving the tree lets go of the pause and the speed.

## Pause, speed or a step changed (the view and the badge refresh).
signal changed

const REASON := &"debug"
## The speeds the bar offers (exclusive choice).
const SPEEDS: Array[float] = [0.25, 0.5, 1.0, 2.0]

## The shortcuts answer (the view turns them off while the bar is hidden).
var keys_on := true

var _stepping := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	TimeFlow.release(REASON)
	TimeFlow.clear_speed(REASON)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not keys_on or key == null or not key.pressed or key.echo or key.alt_pressed:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if key.keycode == KEY_P and key.ctrl_pressed:
		get_viewport().set_input_as_handled()
		toggle_pause()
	elif key.keycode == KEY_PERIOD and not key.ctrl_pressed and not key.shift_pressed:
		get_viewport().set_input_as_handled()
		step()


## The debug pause is held.
func is_paused() -> bool:
	return TimeFlow.is_held(REASON)


func set_paused(on: bool) -> void:
	if on == is_paused():
		return
	if on:
		TimeFlow.hold(REASON)
	else:
		TimeFlow.release(REASON)
	changed.emit()


func toggle_pause() -> void:
	set_paused(not is_paused())


## One physics tick forward (only while the debug pause is the only one holding). True = it ran.
func step(ticks := 1) -> bool:
	if _stepping or not is_paused():
		return false
	_stepping = true
	var ran: bool = await TimeFlow.step(REASON, ticks)
	_stepping = false
	changed.emit()
	return ran


## The debug speed (1.0 = no request).
func speed() -> float:
	return TimeFlow.speed()


func set_speed(factor: float) -> void:
	if is_equal_approx(factor, 1.0):
		TimeFlow.clear_speed(REASON)
	else:
		TimeFlow.set_speed(REASON, factor)
	changed.emit()


## The badge text ("" = no badge): "PAUSED", "0.5x", "PAUSED 0.5x".
func badge_text() -> String:
	var parts := PackedStringArray()
	if is_paused():
		parts.append("PAUSED")
	var v := speed()
	if not is_equal_approx(v, 1.0):
		parts.append(String.num(v, 2) + "x")
	return " ".join(parts)
