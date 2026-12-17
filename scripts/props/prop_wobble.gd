class_name PropWobble
extends Node
## Makes a static prop (the parent Node3D, origin at its base) wobble when the robot bumps into it
## running: a damped spring tilt away from the hit (Disney: overshoot and settle), plus a jolt to
## the physics props resting on top (the mug on the table tips over). The prop never moves.

## Tilt (rad) per m/s of bump speed, capped.
@export var tilt_per_speed := 0.035
@export var max_tilt := 0.08
@export var stiffness := 260.0
@export var damping := 7.0
## Jolt (m/s) given to physics props lying on top, per m/s of bump speed.
@export var jolt := 0.6

var _prop: Node3D
var _base: Basis
var _tilt := Vector2.ZERO   # x: around world X, y: around world Z
var _vel := Vector2.ZERO
var _cooldown := 0.0


func _ready() -> void:
	_prop = get_parent() as Node3D
	_base = _prop.basis
	_prop.add_to_group(&"wobble_prop")
	set_process(false)


## dir = horizontal direction of the hit (from the robot into the prop), speed in m/s.
func bump(dir: Vector3, speed: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = 0.25
	dir.y = 0.0
	dir = dir.normalized()
	# tilting "away" = top moves along dir: rotation around the axis UP x dir
	var kick := clampf(speed * tilt_per_speed, 0.0, max_tilt) * 14.0
	_vel += Vector2(dir.z, -dir.x) * kick
	_jolt_riders(dir, speed)
	set_process(true)


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var acc := -_tilt * stiffness - _vel * damping
	_vel += acc * delta
	_tilt += _vel * delta
	_tilt = _tilt.limit_length(max_tilt)
	_prop.basis = Basis(Vector3.RIGHT, _tilt.x) * Basis(Vector3.BACK, _tilt.y) * _base
	if _tilt.length() < 0.0005 and _vel.length() < 0.005 and _cooldown == 0.0:
		_prop.basis = _base
		set_process(false)


## Physics props resting on top of this prop get a sideways shove, high up so they tip.
func _jolt_riders(dir: Vector3, speed: float) -> void:
	var aabb := _world_aabb()
	for b in get_tree().get_nodes_in_group(&"physics_prop"):
		var rb := b as RigidBody3D
		var p := rb.global_position
		if p.y < aabb.position.y + aabb.size.y * 0.5:
			continue
		if p.x < aabb.position.x or p.x > aabb.end.x or p.z < aabb.position.z or p.z > aabb.end.z:
			continue
		var side := dir.rotated(Vector3.UP, randf_range(-0.6, 0.6))
		rb.apply_impulse((side * jolt * speed + Vector3.UP * 0.5) * rb.mass, Vector3(0, 0.05, 0))
		# and a spin that tips it over (Disney: a little comedy beat)
		rb.apply_torque_impulse(Vector3.UP.cross(side) * 0.004 * speed * rb.mass * 10.0)


func _world_aabb() -> AABB:
	var out := AABB()
	var first := true
	for m: MeshInstance3D in _prop.find_children("*", "MeshInstance3D", true, false):
		var a := m.global_transform * m.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out
