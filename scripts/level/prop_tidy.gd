class_name PropTidy
extends Node
## When a floor is finished, the props pushed around on it hop back home and stack up again (human:
## "quando a gente arruma o local, as coisas voltam pro lugar delas e se organizam"). Every pushable
## prop (group physics_prop) remembers its spawn transform; on FloorPatch.completed the ones whose
## home is on that floor fly back one by one, bottom of a stack first: anticipation squash, an arc
## with the turn, landing with an overshoot and a settle squash. Frozen (kinematic) while flying.
##   PropTidy.attach(level)   after the props exist

const HOP_TIME := 0.55
const STAGGER := 0.12
const APEX := 0.35  # m above the higher of start / home


static func attach(level: Node) -> PropTidy:
	var t := PropTidy.new()
	t.name = "PropTidy"
	level.add_child(t)
	return t


func _ready() -> void:
	for b: Node in get_tree().get_nodes_in_group(&"physics_prop"):
		if b is RigidBody3D:
			b.set_meta(&"home", (b as RigidBody3D).global_transform)
	for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
		p.completed.connect(_on_completed)


func _on_completed(patch: FloorPatch) -> void:
	var list: Array[RigidBody3D] = []
	for b: Node in get_tree().get_nodes_in_group(&"physics_prop"):
		var rb := b as RigidBody3D
		if rb == null or not rb.has_meta(&"home"):
			continue
		var home: Transform3D = rb.get_meta(&"home")
		if not patch.contains(home.origin):
			continue
		var moved := rb.global_position.distance_to(home.origin) > 0.03 \
			or rb.global_basis.y.dot(home.basis.y) < 0.98 or rb.global_basis.z.dot(home.basis.z) < 0.98
		if moved:
			list.append(rb)
	# bottom of a stack lands first
	list.sort_custom(func(a: RigidBody3D, b: RigidBody3D) -> bool:
		return (a.get_meta(&"home") as Transform3D).origin.y < (b.get_meta(&"home") as Transform3D).origin.y)
	for i in list.size():
		_hop(list[i], STAGGER * i)


func _hop(rb: RigidBody3D, delay: float) -> void:
	var home: Transform3D = rb.get_meta(&"home")
	var vis := rb.get_child(0) as Node3D  # the model (collision shapes come after it)
	var base_scale := vis.scale if vis else Vector3.ONE
	var from := rb.global_transform
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rb.freeze = true
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		from = rb.global_transform)
	# anticipation: a quick squash down
	if vis:
		tw.tween_property(vis, ^"scale", base_scale * Vector3(1.15, 0.8, 1.15), 0.1) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(vis, ^"scale", base_scale * Vector3(0.9, 1.15, 0.9), 0.08)
	# the arc (eased), turning into place on the way
	tw.tween_method(func(u: float) -> void:
		var e := u * u * (3.0 - 2.0 * u)
		var p := from.origin.lerp(home.origin, e)
		p.y += sin(u * PI) * (APEX + maxf(from.origin.y, home.origin.y) - minf(from.origin.y, home.origin.y))
		var q := from.basis.get_rotation_quaternion().slerp(home.basis.get_rotation_quaternion(), e)
		rb.global_transform = Transform3D(Basis(q), p), 0.0, 1.0, HOP_TIME)
	# land: squash, overshoot back up, settle
	if vis:
		tw.tween_property(vis, ^"scale", base_scale * Vector3(1.2, 0.75, 1.2), 0.07)
		tw.tween_property(vis, ^"scale", base_scale, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		rb.global_transform = home
		rb.freeze = false
		rb.sleeping = true)
