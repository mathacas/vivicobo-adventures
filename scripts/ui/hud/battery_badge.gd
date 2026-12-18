class_name BatteryBadge
extends Control
## Flashlight battery (DS mold "Battery badge"): a paper pill, bottom-left above the tool badge: bulb icon + a bar that drains.
## Pops in when the flashlight turns on, hides (eases out) once it is off and full again. Low (< 20%): coral fill and a gentle
## pulse. Empty: a small damped shake (a "no!"), the bar stays empty and coral until it recharges. Fed by RobotLights.battery_changed.

const W := 170.0
const H := 44.0
const LOW := 0.2
const BULB := "res://assets/skins/hd/icons/lightbulb.svg"

var value := 1.0         ## 0..1 share
var lit := false         ## the flashlight is on
var showcase := false    ## the DS showcase keeps it visible
var _vis := 0.0          ## eased 0..1 presence
var _vis_v := 0.0
var _shake := 0.0        ## shake amplitude (px), decays
var _t := 0.0
var _bulb: Texture2D


func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = Vector2(W * 0.5, H * 0.5)
	_bulb = load(BULB)
	modulate.a = 0.0


## RobotLights.battery_changed(value, max_value): seconds left / on a full battery.
func on_battery(v: float, mx: float) -> void:
	value = clampf(v / maxf(mx, 0.001), 0.0, 1.0)
	queue_redraw()


func on_empty() -> void:
	_shake = 9.0
	UiSfx.play(&"locked")


func _process(delta: float) -> void:
	_t += delta
	var want := 1.0 if (showcase or lit or value < 0.999) else 0.0
	# spring toward presence: a back-ease pop in, a soft ease out
	_vis_v += ((want - _vis) * 220.0 - _vis_v * 22.0) * delta
	_vis = clampf(_vis + _vis_v * delta, 0.0, 1.3)
	visible = _vis > 0.01 or want > 0.0
	modulate.a = clampf(_vis * 1.6, 0.0, 1.0)
	var pulse := 0.0
	if value < LOW and value > 0.0 and lit:
		pulse = sin(_t * 6.0) * 0.045
	scale = Vector2.ONE * (maxf(_vis, 0.0) * 1.0 + pulse)
	_shake = maxf(_shake - delta * 28.0, 0.0)
	rotation = sin(_t * 70.0) * _shake * 0.006
	position.x += 0.0
	queue_redraw()


func _draw() -> void:
	var low := value < LOW
	var fill: Color = HudStyle.PEACH.darkened(0.1) if low else HudStyle.MINT
	var ink: Color = HudStyle.PEACH.darkened(0.45) if low else HudStyle.PURPLE_DEEP
	draw_style_box(HudStyle.paper(999, 12, 6), Rect2(Vector2.ZERO, size))
	if _bulb:
		draw_texture_rect(_bulb, Rect2(Vector2(16, H * 0.5 - 13), Vector2(26, 26)), false, ink)
	var track := Rect2(Vector2(52, H * 0.5 - 7), Vector2(W - 52 - 16, 14))
	draw_style_box(HudStyle.box(HudStyle.TRACK, 999), track)
	var w := track.size.x * value
	if w > 2.0:
		draw_style_box(HudStyle.box(fill, 999), Rect2(track.position, Vector2(maxf(w, track.size.y), track.size.y)))
