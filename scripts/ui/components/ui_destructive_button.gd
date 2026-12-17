@tool
class_name UIDestructiveButton
extends UIVariantButton
## DESTRUCTIVE action (delete, quit without saving, give up): red, and LOCKED for `arm_time`
## seconds every time it appears, so a double click or a click meant for something else cannot
## go through by accident (same idea as the "Tem certeza?" window of balat-ro). While locked, a
## bar under the text empties; when it is gone, the button unlocks. Then it is HELD to confirm
## (UIHoldConfirm style Delete: red fill, slows down and shakes at the end; DS rule of the
## destructive button, 2026-11-14): the owner listens to `confirmed`, never to `pressed`. Use it
## in a confirmation next to a normal "Cancelar" (an extra question goes in a UIModal on top, it
## never swaps the menu's buttons).

signal armed
## Held to the end (or clicked, with `hold_to_confirm` off): do the destructive thing now.
signal confirmed

## Seconds locked after appearing (0 = never locked).
@export_range(0.0, 10.0, 0.1) var arm_time := 1.5
## Also re-lock whenever the button is shown again (e.g. the confirmation reopens).
@export var rearm_on_show := true
## After the lock, hold to confirm (UIHoldConfirm, style Delete). Off = a click confirms (only
## where a hold would be wrong; say why in the scene).
@export var hold_to_confirm := true

## The hold (null with hold_to_confirm off, or in the editor).
var hold: UIHoldConfirm
var _left := 0.0


func _init() -> void:
	super()
	if variant == null:
		variant = load("res://assets/ui/variants/button_perigo.tres")
		if UISkin.flat and variant:
			# A skin (rule 79): the danger colors are its tokens, not the pixel wine.
			variant = variant.duplicate() as UIVariant
			variant.bg = UIPalette.DANGER
			variant.border = UIPalette.DANGER_DARK
			variant.text = UIPalette.ON_ACCENT


func _ready() -> void:
	super()
	if hold_to_confirm and not Engine.is_editor_hint():
		hold = UIHoldConfirm.new()
		hold.style = UIHoldConfirm.Style.DELETE
		add_child(hold, false, Node.INTERNAL_MODE_FRONT)
		hold.confirmed.connect(func() -> void: confirmed.emit())
	else:
		pressed.connect(func() -> void: confirmed.emit())
	visibility_changed.connect(func() -> void:
		if rearm_on_show and is_visible_in_tree():
			arm())
	arm()


## Locks the button again for `arm_time` seconds.
func arm() -> void:
	if Engine.is_editor_hint() or arm_time <= 0.0:
		disabled = false
		return
	_left = arm_time
	disabled = true
	set_process(true)
	queue_redraw()


## Seconds still locked (0 = ready).
func time_left() -> float:
	return _left


func _process(delta: float) -> void:
	if _left <= 0.0:
		set_process(false)
		return
	_left = maxf(_left - delta, 0.0)
	queue_redraw()
	if _left <= 0.0:
		disabled = false
		armed.emit()


func _draw() -> void:
	if _left <= 0.0 or arm_time <= 0.0:
		return
	# Countdown bar: 1 art px tall, inside the button above the lip, empties right to left.
	var a := UISkin.SCALE
	var full := size.x - 4 * a
	var w := roundf(full * _left / arm_time / a) * a
	var y := size.y - 4 * a
	draw_rect(Rect2(2 * a, y, full, a), Color(UIPalette.TEXT_ON_LIGHT, 0.5))
	draw_rect(Rect2(2 * a, y, w, a), UIPalette.ACCENT)
