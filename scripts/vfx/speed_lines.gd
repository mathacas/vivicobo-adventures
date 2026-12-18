class_name SpeedLines
extends CanvasLayer
## Speed feel over the 3D view (below the HUD), adapted from Vivicos Tennis fire_speed_lines (human
## ok to reuse, copied, not linked): while the robot goes fast (IsoCamera feeds k 0..1) a few soft
## glowing manga lines live in the outer ring, pointing at the robot, each one fading in, gently
## breathing and swapping places after a while; more lines and a bit stronger as k grows. Under them a
## faint warm edge vignette over a light radial smear. Everything eases out when it slows down.
## Much subtler than tennis. No per-frame allocations (preallocated arrays).
##   feed(k, robot_uv, heading_uv, delta)

const SHADER := preload("res://assets/shaders/speed_lines.gdshader")
const MAX_LINES := 12

## Lines at k = 0+ .. k = 1.
@export var lines_range := Vector2i(2, 7)
## Line alpha (calm .. full), inner tip (0..1 of the way from the robot to the border), half width.
@export var alpha_range := Vector2(0.12, 0.26)
@export var inner_radius := Vector2(0.62, 0.8)
@export var width_range := Vector2(0.004, 0.009)
@export var life_range := Vector2(0.9, 1.8)
@export_range(0.05, 1.0, 0.05) var fade_time := 0.25
## Spawn angles lean toward the heading (the world rushes in from the front): 0 = anywhere.
@export_range(0.0, 1.0, 0.05) var heading_bias := 0.5
@export var glow := 0.45
@export var vignette_enabled := true
@export_range(0.0, 1.0, 0.01) var vignette_alpha := 0.2
@export_range(0.05, 2.0, 0.05) var vignette_fade := 0.5

var amount := 0.0  ## eased k (0..1)
var _rect: ColorRect
var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _vig := 0.0
var _heading_ang := -PI * 0.5
var _ang := PackedFloat32Array()
var _r0 := PackedFloat32Array()
var _wid := PackedFloat32Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _alpha := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _on := PackedByteArray()
var _a := PackedVector4Array()
var _b := PackedVector4Array()


func _ready() -> void:
	layer = -1  # over the 3D, under every HUD layer
	_rng.seed = 7
	_ang.resize(MAX_LINES)  # packed arrays are values: resize each one directly
	_r0.resize(MAX_LINES)
	_wid.resize(MAX_LINES)
	_age.resize(MAX_LINES)
	_life.resize(MAX_LINES)
	_alpha.resize(MAX_LINES)
	_phase.resize(MAX_LINES)
	_on.resize(MAX_LINES)
	_a.resize(MAX_LINES)
	_b.resize(MAX_LINES)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)


func _spawn(i: int) -> void:
	var a := _rng.randf_range(-PI, PI)
	a = lerp_angle(a, _heading_ang, heading_bias * _rng.randf())
	_ang[i] = a
	_r0[i] = _rng.randf_range(inner_radius.x, inner_radius.y) - 0.05 * amount
	_wid[i] = _rng.randf_range(width_range.x, width_range.y)
	_age[i] = 0.0
	_life[i] = _rng.randf_range(life_range.x, life_range.y)
	_phase[i] = _rng.randf() * TAU
	_on[i] = 1


func feed(k: float, center: Vector2, heading: Vector2, delta: float) -> void:
	_time += delta
	# builds up softly, lets go a little quicker
	amount = lerpf(amount, clampf(k, 0.0, 1.0), 1.0 - exp(-(3.0 if k > amount else 5.0) * delta))
	if heading.length() > 0.001:
		_heading_ang = heading.angle()
	var want := 0
	if amount > 0.03:
		want = mini(int(round(lerpf(lines_range.x, lines_range.y, amount))), MAX_LINES)
	var living := 0
	for i in MAX_LINES:
		living += _on[i]
	for i in MAX_LINES:
		if living < want and _on[i] == 0 and _alpha[i] <= 0.001:
			_spawn(i)
			living += 1
		elif living > want and _on[i] == 1:
			_on[i] = 0
			living -= 1
	var amax := lerpf(alpha_range.x, alpha_range.y, amount)
	var any := false
	for i in MAX_LINES:
		if _on[i] == 1:
			_age[i] += delta
			if _age[i] >= _life[i]:
				_on[i] = 0  # swap: fades here, a new one spawns elsewhere
		# ease in / out (smoothstep on a linear ramp: no pop)
		_alpha[i] = move_toward(_alpha[i], 1.0 if _on[i] == 1 else 0.0, delta / maxf(fade_time, 0.01))
		var al := smoothstep(0.0, 1.0, _alpha[i]) * amax
		any = any or al > 0.001
		var wob := sin(_time * 1.7 + _phase[i]) * 0.02
		_a[i] = Vector4(_ang[i], _r0[i] + wob, 0.0, al)
		_b[i] = Vector4(_wid[i], 0.0, 0.0, 0.0)
	_vig = move_toward(_vig, amount if vignette_enabled else 0.0, delta / maxf(vignette_fade, 0.01))
	any = any or _vig > 0.001
	_rect.visible = any
	if not any:
		return
	var vs := _rect.get_viewport_rect().size
	_mat.set_shader_parameter(&"aspect", vs.x / maxf(vs.y, 1.0))
	_mat.set_shader_parameter(&"center", center)
	_mat.set_shader_parameter(&"line_count", MAX_LINES)
	_mat.set_shader_parameter(&"line_a", _a)
	_mat.set_shader_parameter(&"line_b", _b)
	_mat.set_shader_parameter(&"glow", glow)
	_mat.set_shader_parameter(&"vignette", smoothstep(0.0, 1.0, _vig))
	_mat.set_shader_parameter(&"vig_alpha", vignette_alpha)
