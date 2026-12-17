@tool
class_name UIMotion
extends Resource
## ONE way a panel comes in and goes out (rule 53, docs/arquitetura.md; "Movimento" in
## docs/design-system.md). Pure description: never touches a node (UIReveal plays it).
## Presets: assets/ui/motion/motion_*.tres (rise, drop, side_left, side_right, pop).
##   In:  from `distance` px away, eases in, passes `overshoot` px beyond its place at `time_in`,
##        then settles back on 0 in `settle_time`.
##   Out: straight (no overshoot), easing out of the screen in `time_out`, from wherever it is.
## Every value is whole pixels: the offset is rounded once, along one axis.

enum From { BOTTOM, TOP, LEFT, RIGHT, IN_PLACE }

## Side it comes in from (IN_PLACE = a short rise of `distance` px from below).
@export var from := From.BOTTOM
## Pixels it travels (0 = "until it is off the screen", measured from the panel's edge at play time).
@export var distance := 0
## Seconds from the start to the top of the overshoot.
@export_range(0.0, 2.0, 0.01) var time_in := 0.20
## Seconds to settle back from the overshoot to its place.
@export_range(0.0, 1.0, 0.01) var settle_time := 0.08
## Seconds to leave.
@export_range(0.0, 2.0, 0.01) var time_out := 0.12
## Whole pixels it goes beyond its place before settling (in only; the way out never has one).
@export_range(0, 8, 1) var overshoot := 3
## Seconds before the way in starts (the panel waits off the screen).
@export_range(0.0, 1.0, 0.01) var delay := 0.0


## Unit vector pointing from the panel's place to where it comes from.
func direction() -> Vector2i:
	match from:
		From.TOP:
			return Vector2i.UP
		From.LEFT:
			return Vector2i.LEFT
		From.RIGHT:
			return Vector2i.RIGHT
	return Vector2i.DOWN


## Pixels away (along `direction()`) the panel starts (never negative): `distance`, or just off `area` (0, 0 to
## `area`, the CanvasLayer's base size) for a panel at `rect` (its layout rect in that space).
func travel(rect: Rect2, area: Vector2) -> int:
	return maxi(_travel(rect, area), 0)


func _travel(rect: Rect2, area: Vector2) -> int:
	if distance > 0 or from == From.IN_PLACE:
		return maxi(distance, 0)
	match from:
		From.TOP:
			return ceili(rect.end.y)
		From.LEFT:
			return ceili(rect.end.x)
		From.RIGHT:
			return ceili(area.x - rect.position.x)
	return ceili(area.y - rect.position.y)


## Seconds the whole way in takes (without the delay).
func in_duration() -> float:
	return time_in + settle_time


## Along-the-axis pixels at `t` seconds into the way in, starting `start` px away (the full
## travel, or where a way out was interrupted). Ends on exactly 0; peaks at -overshoot.
func in_px(t: float, start: float) -> int:
	if t <= 0.0:
		return roundi(start)
	if t < time_in:
		var u := _ease_out(t / time_in)
		return roundi(lerpf(start, -overshoot, u))
	if t < time_in + settle_time:
		var v := _ease_in_out((t - time_in) / settle_time)
		return roundi(lerpf(-overshoot, 0.0, v))
	return 0


## Along-the-axis pixels at `t` seconds into the way out, from `start` px (0 = its place) to
## `end` px (the full travel).
func out_px(t: float, start: float, end: float) -> int:
	if time_out <= 0.0 or t >= time_out:
		return roundi(end)
	return roundi(lerpf(start, end, _ease_in(maxf(t, 0.0) / time_out)))


## The offset at `t` seconds into a full way in, for a panel at `rect` in `area` (pure).
func offset_at(t: float, rect: Rect2, area: Vector2) -> Vector2i:
	return direction() * in_px(t, travel(rect, area))


static func _ease_out(u: float) -> float:
	var k := 1.0 - clampf(u, 0.0, 1.0)
	return 1.0 - k * k * k


static func _ease_in(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u


static func _ease_in_out(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)
