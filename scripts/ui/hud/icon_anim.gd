class_name IconAnim
extends RefCounted
## Loop curves of the animated tool icons (ToolWheel._icon: HUD pill + pointed wheel slice). The robot's
## top LED screen (top_screen.gdshader) runs the same curves in GLSL: keep them in step.
## u = loop phase 0..1. Disney feel: anticipation, ease, overshoot, squash and stretch.

const WATER_S := 1.8    ## s per drip loop
const BUBBLE_S := 2.4   ## s per bubble life (3 bubbles, offset by a third)
const STAR_S := 2.0     ## s per twinkle
const THINNER_S := 2.6  ## s per tilt-pour-back


static func back_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + 2.70158 * x * x * x + 1.70158 * x * x


static func phase(t: float, period: float, offset := 0.0) -> float:
	return fposmod(t / period + offset, 1.0)


## Water drop hop: x = lift (fraction of the icon height, + = up), y = stretch (+ tall/thin,
## - squashed); scale about the drop's bottom: (1 - y * 0.7, 1 + y).
static func water(u: float) -> Vector2:
	if u < 0.25:  # anticipation: rises and stretches
		var e := smoothstep(0.0, 1.0, u / 0.25)
		return Vector2(0.06 * e, 0.1 * e)
	if u < 0.42:  # falls (ease in), still stretched
		var x := (u - 0.25) / 0.17
		return Vector2(lerpf(0.06, -0.05, x * x), 0.1)
	var d := u - 0.42  # lands: squash, wobbling back (overshoot and settle)
	return Vector2(-0.05 * (1.0 - smoothstep(0.0, 1.0, minf(d / 0.3, 1.0))), -0.22 * exp(-d * 12.0) * cos(d * 38.0))


## Soap bubble size: pops in with overshoot, wobbles, swells (anticipation), pops to nothing.
static func bubble(u: float) -> float:
	if u < 0.14:
		return back_out(u / 0.14)
	if u < 0.7:
		return 1.0 + 0.05 * sin((u - 0.14) * TAU * 2.0)
	if u < 0.8:
		return 1.0 + 0.18 * smoothstep(0.0, 1.0, (u - 0.7) / 0.1)
	return 0.0


## The little "pop" ring right after a bubble bursts: 0..1 progress, -1 = none.
static func bubble_ring(u: float) -> float:
	return (u - 0.8) / 0.12 if u >= 0.8 and u < 0.92 else -1.0


## Small twinkle star size (wax): pops in with overshoot, holds, shrinks away, rests.
static func twinkle(u: float) -> float:
	if u < 0.25:
		return back_out(u / 0.25)
	if u < 0.45:
		return 1.0
	if u < 0.6:
		return 1.0 - smoothstep(0.0, 1.0, (u - 0.45) / 0.15)
	return 0.0


## Thinner squeeze bottle (human: squeeze, not tilt): width scale. It puffs out a touch
## (anticipation), is squeezed in fast, holds while the drop spurts, springs back past full and
## settles. Height follows: 1 + (1 - width) * 0.6, scaled about the bottle's bottom.
static func squeeze(u: float) -> float:
	if u < 0.15:
		return 1.0 + 0.05 * smoothstep(0.0, 1.0, u / 0.15)
	if u < 0.25:
		var x := (u - 0.15) / 0.1
		return lerpf(1.05, 0.78, 1.0 - (1.0 - x) * (1.0 - x))  # ease out: a quick squeeze
	if u < 0.4:
		return 0.78
	if u < 0.7:
		return lerpf(0.78, 1.0, back_out((u - 0.4) / 0.3))
	return 1.0


## Thinner drop spurting from the spout: x = flight 0..1 (an arc up and out, then down), y = size
## 0..1 (pops out, shrinks away); y = 0 when there is none.
static func thinner_drop(u: float) -> Vector2:
	if u < 0.22 or u > 0.6:
		return Vector2.ZERO
	var x := (u - 0.22) / 0.38
	return Vector2(x, smoothstep(0.0, 0.12, x) * (1.0 - smoothstep(0.75, 1.0, x)))
