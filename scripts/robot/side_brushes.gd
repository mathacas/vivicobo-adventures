class_name RobotSideBrushes
extends Node3D
## Scrub side brushes (SQUARE, Robot.scrubbing): two small white discs that swing out past the front
## of the robot, like a Roomba's side brushes, and spin. Child of the robot's visual pivot (_body), so
## they lean and bounce with it; the collision never changes (they are visual + the scrub points).
## Animation (Disney): on press a quick tuck-in (anticipation), then out on an under-damped spring
## (overshoot, settle); the spin eases up and coasts down after release (follow-through). Each disc
## folds in when a wall is right in front of it, so it never pokes through.
##   set_on(bool) each physics step, disc_points() -> world positions of the two disc centres.

const DISC_R := 0.07         ## m, the chubby white disc (Blender: robot_parts.glb "BrushR")
const ANGLE := 0.48          ## rad from straight ahead (left and right): close together in front
const PARTS := preload("res://assets/models/robot/robot_parts.glb")
const R_IN := 0.08           ## m from the robot centre when folded (hidden under the shell)
const R_OUT := 0.15          ## m when out: tucked under the body, the disc peeks ~5 cm past the 17 cm body
const Y := 0.006
const WIND_UP := 0.07        ## s of tuck-in before it swings out
const K := 260.0             ## spring stiffness
const C := 15.0              ## damping (< 2 sqrt(K): one soft overshoot)
const SPIN := 26.0           ## rad/s at full speed
const WHITE := Color(0.96, 0.96, 0.94)
const VIS := 1.3             ## the discs drawn bigger than the scrub circle (human: bigger, chubbier)
const TALL := 2.0            ## and taller: puffy scrub pads the robot leans back on
const TILT := 0.085          ## rad the body leans back while the brushes are out (Robot._animate_body reads tilt())

## 0 folded .. 1 out (it overshoots a little past 1 and below 0).
var ext := 0.0
var _ext_v := 0.0
var _on := false
var _wind := 0.0
var _spin_w := 0.0
var _spin := 0.0
var _reach := [1.0, 1.0]     ## per disc, 0..1 of R_OUT allowed by a wall ahead
var _discs: Array[Node3D] = []
var _robot: Node3D


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = WHITE
	mat.roughness = 0.45
	mat.emission_enabled = true  # a touch of self-light: reads white even in the shade under the robot
	mat.emission = Color(0.12, 0.12, 0.12)
	# a plain, chubby white disc with a soft bevel (modelled in Blender, approved by the human)
	var parts := PARTS.instantiate()
	var disc_mesh: Mesh = (parts.find_child("BrushR", true, false) as MeshInstance3D).mesh
	parts.free()
	for side in [-1.0, 1.0]:
		var d := Node3D.new()
		d.name = "Disc%s" % ("L" if side < 0.0 else "R")
		add_child(d)
		_mesh(d, disc_mesh, mat, Vector3(0, -Y + 0.001, 0))  # the mesh sits on its own floor (y 0.002)
		d.visible = false
		_discs.append(d)


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


func set_on(on: bool) -> void:
	if on and not _on:
		_wind = WIND_UP
	_on = on


## 0..1: how much the brushes are actually out (scrub strength follows it).
func amount() -> float:
	return clampf(ext, 0.0, 1.0)


## World positions of the two disc centres (on the floor).
func disc_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 2:
		out.append(_robot.global_transform * _local(i, clampf(ext, 0.0, 1.0)))
	return out


func _local(i: int, e: float) -> Vector3:
	var side := -1.0 if i == 0 else 1.0
	var a := side * ANGLE * lerpf(1.25, 1.0, clampf(e, 0.0, 1.0))  # swings forward as it comes out
	var r := lerpf(R_IN, lerpf(R_IN, R_OUT, _reach[i]), e)
	return Vector3(sin(a) * r, Y, -cos(a) * r)  # forward is -Z


func tick(robot: Node3D, delta: float) -> void:
	_robot = robot
	var target := 0.0
	if _on:
		if _wind > 0.0:
			_wind -= delta
			target = -0.3  # anticipation: tuck in first
		else:
			target = 1.0
	_ext_v += (K * (target - ext) - C * _ext_v) * delta
	ext = clampf(ext + _ext_v * delta, -0.35, 1.25)
	# spin: eases up fast while on, coasts down after (follow-through)
	var w_want := SPIN if _on else 0.0
	_spin_w = lerpf(_spin_w, w_want, 1.0 - exp(-(6.0 if w_want > _spin_w else 1.4) * delta))
	_spin = fposmod(_spin + _spin_w * delta, TAU)
	_fold_at_walls(robot)
	for i in 2:
		var d := _discs[i]
		d.visible = ext > 0.02 or _spin_w > 1.0
		var p := _local(i, ext)
		d.position = Vector3(p.x, Y, p.z)
		var side := -1.0 if i == 0 else 1.0
		d.rotation.y = -side * _spin  # both sweep dirt in toward the front middle
		# squash and stretch: wide and flat when landing past 1, slim while folding
		var over := ext - 1.0
		var sxz := lerpf(0.55, 1.0, clampf(ext, 0.0, 1.0)) * (1.0 + maxf(over, 0.0) * 0.6)
		d.scale = Vector3(sxz * VIS, (1.0 - maxf(over, 0.0) * 0.8) * TALL, sxz * VIS)


## Short rays from the robot centre toward each disc: a wall closer than the disc edge folds that disc.
func _fold_at_walls(robot: Node3D) -> void:
	if not robot.is_inside_tree():
		return
	var space := robot.get_world_3d().direct_space_state
	for i in 2:
		var tip: Vector3 = robot.global_transform * (_local_dir(i) * (R_OUT + DISC_R * 1.1))
		var from := robot.global_position + Vector3(0, 0.04, 0)
		tip.y = from.y
		var q := PhysicsRayQueryParameters3D.create(from, tip)
		q.exclude = [robot.get_rid()] if robot is CollisionObject3D else []
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		var want := 1.0
		if hit:
			var dist := from.distance_to(hit.position) - DISC_R * 0.8
			want = clampf((dist - R_IN) / (R_OUT - R_IN), 0.0, 1.0)
		_reach[i] = lerpf(_reach[i], want, 0.5)


func _local_dir(i: int) -> Vector3:
	var side := -1.0 if i == 0 else 1.0
	return Vector3(sin(side * ANGLE), 0, -cos(side * ANGLE))


## Rad the robot body should lean back (nose up) while the brushes are out, following the disc spring,
## so it overshoots and settles with them (human: lean back like the polish pad pop). Positive = nose up.
func tilt() -> float:
	return TILT * clampf(ext, -0.3, 1.2)
