@tool
extends Button
## A button you HOLD to confirm (destructive: it overwrites work), shared by the GPC tools.
## It fills from the left while held; letting go early, or leaving it with the pointer, does nothing.
## Usage: const S = preload("res://addons/gpc_master_tool/gpc_style.gd")  ->  S.hold_button(...)
## (the game has its own UIHoldConfirm; this one is tools only).

signal confirmed

## Seconds to hold.
var hold_time := 1.0
## Fill colour while held (the factory sets it from gpc_style).
var fill_color := Color(1, 1, 1)
var _t := -1.0


func _init() -> void:
	button_down.connect(_on_down)
	button_up.connect(_cancel)
	mouse_exited.connect(_cancel)
	set_process(false)


func _on_down() -> void:
	_t = 0.0
	set_process(true)


func _cancel() -> void:
	_t = -1.0
	set_process(false)
	queue_redraw()


## 0..1 while held, 0 when idle.
func progress() -> float:
	return clampf(_t / hold_time, 0.0, 1.0) if _t >= 0.0 else 0.0


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if _t >= hold_time:
		_cancel()
		confirmed.emit()
		return
	queue_redraw()


func _draw() -> void:
	if _t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(roundf(size.x * progress()), size.y)), Color(fill_color, 0.5))
