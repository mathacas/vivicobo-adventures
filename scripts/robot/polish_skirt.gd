class_name RobotPolishSkirt
extends Node3D
## Polish skirt (Cera + SQUARE, Robot.polishing): a big, chubby white pad (Blender:
## robot_parts.glb "PolishSkirt", a bit wider than the body) that pops out under the robot, so the
## whole robot becomes a polisher. Child of the robot (on the floor, not on the visual pivot).
## Animation (Disney): pressing makes the robot hop (Robot._tick_hop: crouch, stretch, land squash);
## the pad pops out near the top of the hop on an under-damped spring (overshoot, wide-and-flat
## squash, settle) and the robot lands on it. Releasing hops again: the pad shrinks away while the
## robot is in the air and it lands on the floor with a squash. It spins while out (eases up, coasts).
##   set_on(bool) each physics step (true when it changed: the robot hops), tick(), lift(), amount().

const PARTS := preload("res://assets/models/robot/robot_parts.glb")
const RADIUS := 0.212          ## m, the pad (polishes this whole circle)
const TALL := 1.6              ## the pad mesh stretched up: taller than a rug (Rug.RUG_H 0.022), so a rug never pokes over it (human)
const H := 0.026 * TALL        ## m, pad top: the body rides up by this while it is out
const POP_DELAY := 0.17        ## s after the press (hop crouch + half the air time): pops at the top
const K := 230.0
const C := 13.0                ## < 2 sqrt(K): one soft overshoot
const SPIN := 9.0              ## rad/s while polishing

var ext := 0.0                 ## 0 gone .. 1 out (overshoots a little)
var _ext_v := 0.0
var _on := false
var _delay := 0.0
var _spin_w := 0.0
var _pad: MeshInstance3D


func _ready() -> void:
	name = "PolishSkirt"
	var parts := PARTS.instantiate()
	var src := parts.find_child("PolishSkirt", true, false) as MeshInstance3D
	_pad = MeshInstance3D.new()
	_pad.mesh = src.mesh
	var mat := (src.get_active_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.roughness = 0.6
	mat.emission_enabled = true  # stays white under the robot's shadow
	mat.emission = Color(0.1, 0.1, 0.1)
	_pad.material_override = mat
	parts.free()
	add_child(_pad)
	_pad.visible = false


## Returns true when the state changed (the robot hops on and off the pad).
func set_on(on: bool) -> bool:
	if on == _on:
		return false
	_on = on
	_delay = POP_DELAY if on else 0.0
	return true


func tick(delta: float) -> void:
	var target := 0.0
	if _on:
		_delay -= delta
		target = 1.0 if _delay <= 0.0 else 0.0
	_ext_v += (K * (target - ext) - C * _ext_v) * delta
	ext = clampf(ext + _ext_v * delta, -0.2, 1.3)
	var w_want := SPIN if _on else 0.0
	_spin_w = lerpf(_spin_w, w_want, 1.0 - exp(-(4.0 if w_want > _spin_w else 1.5) * delta))
	_pad.rotation.y = fposmod(_pad.rotation.y + _spin_w * delta, TAU)
	var e := maxf(ext, 0.0)
	_pad.visible = e > 0.01
	# squash and stretch: past 1 it spreads wide and flat, growing in it is a little tall
	var over := ext - 1.0
	var sxz := e * (1.0 + maxf(over, 0.0) * 0.5)
	var sy := clampf(e, 0.0, 1.0) * (1.0 - maxf(over, 0.0) * 0.9) + (1.0 - clampf(e, 0.0, 1.0)) * 0.3 * e
	_pad.scale = Vector3(maxf(sxz, 0.001), maxf(sy * TALL, 0.001), maxf(sxz, 0.001))


## How high the body rides on the pad (m).
func lift() -> float:
	return H * clampf(ext, 0.0, 1.0)


## 0..1: how much the pad is out (polish strength follows it).
func amount() -> float:
	return clampf(ext, 0.0, 1.0)
