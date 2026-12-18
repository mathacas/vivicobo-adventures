class_name WingFlap
extends Node3D
## The wings (asas_anjo.glb: hinges WingL / WingR at the sides): a lazy idle flap, faster and wider with speed,
## a big flurry on a hop (upward kick of the mount), eased in and out (sine flap with a quick downstroke).
## RobotModel adds one when the wings are worn.

@export var idle_rate := 2.2      ## flaps per second standing
@export var run_rate := 6.0       ## extra flaps per second at full speed
@export var idle_amp := 0.18      ## rad
@export var run_amp := 0.45
@export var full_speed := 1.0     ## m/s

var _l: Node3D
var _r: Node3D
var _rest_l := Basis()
var _rest_r := Basis()
var _phase := 0.0
var _drive := 0.0
var _hop := 0.0
var _p := Vector3.ZERO
var _vy := 0.0
var _started := false


func setup(inst: Node3D) -> bool:
	name = "WingFlap"
	_l = _hinge(inst, "WingL")  # exact (or "WingL_001"...): "WingR*" also matched WingRoot
	_r = _hinge(inst, "WingR")
	if _l == null or _r == null:
		return false
	_rest_l = _l.basis
	_rest_r = _r.basis
	return true


## Physics tick, not _process: with physics interpolation on, global positions only change on physics ticks,
## so per-frame reads at a higher render rate saw stalls and jumps (velocity spikes: the jitter the human saw).
func _physics_process(delta: float) -> void:
	if _l == null or delta <= 0.0 or not is_inside_tree():
		return
	var p := global_position
	if not _started or (p - _p).length() > 0.5:
		_p = p
		_started = true
	var v := (p - _p) / delta
	_p = p
	if v.y - _vy > 0.25:   # a take-off: flurry
		_hop = 1.0
	_vy = v.y
	_hop = maxf(_hop - delta * 1.6, 0.0)
	var spd := clampf(Vector2(v.x, v.z).length() / full_speed, 0.0, 1.0)
	_drive = lerpf(_drive, maxf(spd, _hop), 1.0 - exp(-3.0 * delta))
	_phase += delta * (idle_rate + run_rate * _drive) * TAU
	# quick downstroke, slower upstroke: skew the sine
	var s := sin(_phase + 0.35 * sin(_phase))
	var amp := idle_amp + run_amp * _drive
	var ang := s * amp + 0.15 * _drive   # held a little higher when flying along
	# rotate about the robot's forward axis: left wing up = +ang about -Z in its own (scaled) frame
	# the customizer's per-side turn + size (RobotModel._pair_sides) wraps the flap
	_l.basis = (_l.get_meta(&"side_basis", Basis()) as Basis) * Basis(Vector3.BACK, -ang) * _rest_basis(_l, _rest_l)
	_r.basis = (_r.get_meta(&"side_basis", Basis()) as Basis) * Basis(Vector3.BACK, ang) * _rest_basis(_r, _rest_r)


## The hinge node named `base`, or `base` + "_<n>" (Blender's duplicate suffix after export).
static func _hinge(inst: Node, base: String) -> Node3D:
	for n: Node in inst.find_children("*", "Node3D", true, false):
		if n.name == base or (String(n.name).begins_with(base + "_") and String(n.name).trim_prefix(base + "_").is_valid_int()):
			return n as Node3D
	return null


func _rest_basis(n: Node3D, fallback: Basis) -> Basis:
	return (n.get_meta(&"rest_xf") as Transform3D).basis if n.has_meta(&"rest_xf") else fallback
