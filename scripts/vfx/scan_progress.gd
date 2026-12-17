class_name ScanProgress
extends Control
## Screen-space "analysing" pie over a new dirt (RobotScanner): a small translucent black disc that a vivid green
## wedge fills clockwise from the top; at 1 it pops and is gone (the scan card appears). Drawn in the
## UI layer so the colours are not tone-mapped (human: "bem vivo, chamando atenção").

const GREEN := Color(0.18, 0.95, 0.25)
const BACK := Color(0, 0, 0, 0.45)  # translucent black disc (human: no white, no outline)

@export var radius := 13.0
var progress := 0.0
var pop := 1.0  ## scale (eased by RobotScanner: overshoot in, burst out)
var alpha := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := radius * pop
	if r <= 0.5:
		return
	draw_circle(Vector2.ZERO, r, Color(BACK, BACK.a * alpha))
	if progress > 0.0:
		var pts := PackedVector2Array([Vector2.ZERO])
		var steps := maxi(int(48 * progress), 2)
		for i in steps + 1:
			var a := -PI * 0.5 + TAU * progress * float(i) / steps
			pts.append(Vector2(cos(a), sin(a)) * (r - 2.0))
		draw_colored_polygon(pts, Color(GREEN, alpha))
