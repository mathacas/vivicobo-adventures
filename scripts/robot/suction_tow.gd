class_name SuctionTow
extends RefCounted
## Aspirar (Robot.suctioning) also PULLS light physics props (group "physics_prop": rubber duck,
## slippers, towels, toilet roll) lying almost against the body, on ANY side (human: not to the front).
## On grab the prop moves straight in until it touches the body and sticks at that contact point: its
## direction is kept in the robot's LOCAL frame, so it turns and travels with the robot. Held by a
## spring, never teleported: a wall drags and scrapes it, and it keeps trying to get back to its spot.
##
## Feel (Disney): on grab a small anticipation tug (the prop hops a touch up and away, as if the air
## caught it), then it is drawn in and stays tight against the body (human: no flinging) until release.
## Its velocity tracks the contact spot (which moves and turns with the robot) plus a capped pull back to it,
## so nothing winds up and nothing is thrown. The spot sits at the prop's REAL collision extent toward the
## robot (its convex hull points), touching the body, and the prop never sinks below where it was lying.
## Up to MAX_TOWED at once. On release it stays exactly where it is: no throw, no snap back.
## The robot drives a little slower while towing (speed_mult).

const MAX_MASS := 0.15        ## kg: only light props (the bin, mugs and pot stay put)
const MAX_TOWED := 2
const GRAB_GAP := 0.06        ## m between the body and the prop's edge: grabbed only when almost touching
const TUG_TIME := 0.12        ## s of anticipation before the pull
const PULL_GAIN := 30.0       ## 1/s: velocity toward the spot per metre off it
const PULL_MAX := 3.0         ## m/s: that pull is capped (a wall drags and scrapes it; when it frees itself it is not flung)
const TRACK := 45.0           ## 1/s: how fast its velocity locks onto the wanted one (tight, a touch of lag)
const LOST := 1.5             ## m off its spot (stuck behind furniture while the robot drove away): let go
const SPEED := 0.88           ## drive speed x while towing anything
const GAP := 0.012            ## m between the robot collider and the prop's hull: touching

## Each: {body, t (s since grab), dir (unit, robot-local), prev (last spot), dy (rest height over the robot)}
var towed: Array[Dictionary] = []


func speed_mult() -> float:
	return SPEED if not towed.is_empty() else 1.0


func is_towed(rb: RigidBody3D) -> bool:
	for e: Dictionary in towed:
		if e.body == rb:
			return true
	return false


## Called every physics step by the robot. `on` = sucking with the air really flowing.
func tick(robot: Robot, on: bool, delta: float) -> void:
	if not on:
		release_all()
		return
	var rp := robot.global_position
	if towed.size() < MAX_TOWED:
		_grab(robot, rp)
	var rv := Vector3(robot.velocity.x, 0.0, robot.velocity.z)
	var yaw := Basis(Vector3.UP, robot.global_rotation.y)
	for i in range(towed.size() - 1, -1, -1):
		var e: Dictionary = towed[i]
		var rb: RigidBody3D = e.body
		if not is_instance_valid(rb) or rb.freeze:
			towed.remove_at(i)
			continue
		e.t += delta
		rb.sleeping = false
		var d := yaw * (e.dir as Vector3)
		var spot := rp + d * hold_dist(rb, d, Robot.RADIUS + GAP)  # its hull just touching the body, turning with the robot
		var spot_v := (spot - (e.prev as Vector3)) / delta if e.prev != null else rv
		e.prev = spot
		var off := Vector3(spot.x - rb.global_position.x, 0.0, spot.z - rb.global_position.z)
		if off.length() > LOST:
			_let_go(rb)
			towed.remove_at(i)
			continue
		var v := rb.linear_velocity
		if e.t > TUG_TIME:  # (the anticipation hop plays out first)
			var want := Vector3(spot_v.x, 0.0, spot_v.z) + (off * PULL_GAIN).limit_length(PULL_MAX)
			var flat := Vector3(v.x, 0.0, v.z).lerp(want, 1.0 - exp(-TRACK * delta))
			v = Vector3(flat.x, v.y, flat.z)
		# never below where it was lying (relative to the robot, so it climbs onto a rug with it)
		var floor_y := rp.y + (e.dy as float)
		if rb.global_position.y < floor_y - 0.002:
			rb.global_position.y = floor_y
			v.y = maxf(v.y, 0.0)
		rb.linear_velocity = v
		rb.angular_velocity *= exp(-6.0 * delta)  # it wobbles, but does not spin around


func release_all() -> void:
	for e: Dictionary in towed:
		if is_instance_valid(e.body):
			_let_go(e.body)
	towed.clear()


## Stays exactly where it is: no throw.
func _let_go(rb: RigidBody3D) -> void:
	rb.linear_velocity = Vector3(0.0, minf(rb.linear_velocity.y, 0.0), 0.0)
	rb.angular_velocity = Vector3.ZERO


func _grab(robot: Robot, rp: Vector3) -> void:
	var best: RigidBody3D = null
	var best_gap := INF
	for n: Node in robot.get_tree().get_nodes_in_group(&"physics_prop"):
		var rb := n as RigidBody3D
		if rb == null or rb.freeze or rb.mass > MAX_MASS or is_towed(rb):
			continue
		var d := Vector3(rb.global_position.x - rp.x, 0.0, rb.global_position.z - rp.z)
		var gap := d.length() - hold_dist(rb, d.normalized(), Robot.RADIUS)  # how far its hull is from touching
		if gap > GRAB_GAP or d.length() < 0.001:
			continue
		if gap < best_gap:
			best_gap = gap
			best = rb
	if best == null:
		return
	# the side it lies on, in the robot's own frame: it sticks there and turns with the robot
	var dn := Vector3(best.global_position.x - rp.x, 0.0, best.global_position.z - rp.z).normalized()
	var local := Basis(Vector3.UP, -robot.global_rotation.y) * dn
	towed.append({"body": best, "t": 0.0, "dir": local, "prev": null, "dy": best.global_position.y - rp.y})
	# anticipation: a small hop up and away (the air catches it), then the spring draws it in
	var away := Vector3(best.global_position.x - rp.x, 0.0, best.global_position.z - rp.z).normalized()
	best.linear_velocity += away * 0.18 + Vector3.UP * 0.55
	best.sleeping = false


## The prop's collision hull as flat offsets from its origin (convex hull points, box corners; its meshes'
## bounds if neither). Measured from the origin, which can sit far off the mesh centre (the slippers).
static func _hull(rb: RigidBody3D) -> PackedVector3Array:
	var o := rb.global_position
	var out := PackedVector3Array()
	for c: Node in rb.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var pts := PackedVector3Array()
		if cs.shape is ConvexPolygonShape3D:
			pts = (cs.shape as ConvexPolygonShape3D).points
		elif cs.shape is BoxShape3D:
			var h := (cs.shape as BoxShape3D).size * 0.5
			for k in 8:
				pts.append(Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z))
		var xf := cs.global_transform
		for p: Vector3 in pts:
			var w := xf * p - o
			out.append(Vector3(w.x, 0.0, w.z))
	if out.is_empty():
		for m: Node in rb.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var a := mi.get_aabb()
			for k in 8:
				var w := mi.global_transform * (a.position + a.size * Vector3(k & 1, (k >> 1) & 1, (k >> 2) & 1)) - o
				out.append(Vector3(w.x, 0.0, w.z))
	return out


## How far from the robot's centre the prop's ORIGIN must sit along `d` (flat unit, robot -> prop) so its
## hull just touches a circle of radius `rr`: the true contact distance (a point off to the side touches the
## round body later than one straight ahead, so a projection alone left a gap).
static func hold_dist(rb: RigidBody3D, d: Vector3, rr: float) -> float:
	var best := 0.0
	for w: Vector3 in _hull(rb):
		var u := w.dot(d)
		var s2 := w.length_squared() - u * u
		if s2 < rr * rr:
			best = maxf(best, -u + sqrt(rr * rr - s2))
	return best if best > 0.0 else rr


## Tests: the gap between the prop's hull and the robot's body (m; negative = overlapping).
static func hull_gap(rb: RigidBody3D, robot_pos: Vector3) -> float:
	var o := rb.global_position - robot_pos
	var m := INF
	for w: Vector3 in _hull(rb):
		m = minf(m, Vector2(o.x + w.x, o.z + w.z).length())
	return m - Robot.RADIUS
