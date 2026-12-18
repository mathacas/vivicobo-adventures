class_name AntennaSpring
extends Node3D
## A floppy antenna: SpringBoneSimulator3D on a 4-bone chain built in code from the antenna glb's node chain
## (Seg1 > Seg2 > Seg3 > Tip, the rigid stalk pieces; same technique as vivicos-chibi's chibi_springs.gd,
## tuned soft). The simulation runs in WORLD space, so the robot's own motion makes it move: it bends back
## while driving (plus an "air" pull against the travel), curves on circles, wobbles "toin-oin" when the
## robot stops (low drag: it keeps swinging), and its pivot squashes + boings on hops.
## RobotModel makes one per worn antenna: AntennaSpring.new().setup(inst) under the accessory's pivot.

## Spring of the chain (engine units: stiffness = pull back to the rest pose, drag = 0..1 velocity loss
## per tick). Low drag = long wobble. The tip bones are softer than the root (a whip).
@export var stiffness := 0.25
@export var drag := 0.2
@export var tip_softness := 0.9   ## the tip's stiffness = stiffness x this
@export var air := 0.12             ## "gravity" pulled against the travel, per m/s (it leans back driving)
@export var air_max := 0.4
@export var hop_squash := 0.006    ## squash per m/s^2 of the mount's vertical acceleration

var skeleton: Skeleton3D
var sim: SpringBoneSimulator3D
var _nodes: Array[Node3D] = []
var _pivot: Node3D
var _p := Vector3.ZERO
var _v := Vector3.ZERO
var _started := false
var _sq := 0.0
var _sq_v := 0.0
var _bend := 0.0
var _tip_off := Vector3.ZERO
var _vs := Vector3.ZERO     ## smoothed velocity: the raw per-frame one jitters (interpolated physics), which
                            ## made the pull and the squash flicker
var _dir := Vector3.DOWN    ## smoothed pull direction
var _settle := 0.6           ## s after equipping with no simulation: the antenna appears still, then lives
var _shown: Array = []      ## per bone: the low-passed rotation actually shown (see _copy_poses)
@export var smooth_hz := 2.0  ## shown-pose low-pass cut: no tremble above it


## Builds the rig on `inst` (the antenna glb root). Returns false (and does nothing) when the glb has no
## Seg chain; then the antenna stays rigid.
func setup(inst: Node3D) -> bool:
	name = "AntennaSpring"
	var names := ["Seg1*", "Seg2*", "Seg3*", "Tip*"]
	for n in names:
		var node := inst.find_child(n, true, false) as Node3D
		if node == null:
			_nodes.clear()
			return false
		_nodes.append(node)
	skeleton = Skeleton3D.new()
	skeleton.name = "AntennaRig"
	_nodes[0].get_parent().add_child(skeleton)  # Seg1's own frame: bone poses map 1:1 onto the nodes
	for k in _nodes.size():
		skeleton.add_bone("b%d" % k)
		if k > 0:
			skeleton.set_bone_parent(k, k - 1)
		var rest := _nodes[k].transform
		skeleton.set_bone_rest(k, rest)
		skeleton.set_bone_pose(k, rest)
	sim = SpringBoneSimulator3D.new()
	sim.name = "Spring"
	skeleton.add_child(sim)
	sim.set_setting_count(1)
	sim.set_root_bone_name(0, "b0")
	sim.set_end_bone_name(0, "b3")
	sim.set_extend_end_bone(0, true)
	sim.set_end_bone_direction(0, SpringBoneSimulator3D.BONE_DIRECTION_PLUS_Y)
	sim.set_end_bone_length(0, _nodes[3].transform.origin.length() * 0.6)  # the ball's weight past the tip
	sim.set_center_from(0, SpringBoneSimulator3D.CENTER_FROM_WORLD_ORIGIN)
	sim.set_radius(0, 0.002)
	sim.set_enable_all_child_collisions(0, false)
	sim.set_gravity(0, 0.0)
	sim.set_gravity_direction(0, Vector3.DOWN)
	sim.set_individual_config(0, true)
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS  # in step with the robot
	skeleton.skeleton_updated.connect(_copy_poses)
	return true


func _ready() -> void:
	_pivot = get_parent() as Node3D
	if sim:
		_apply_params()  # the joints exist once the skeleton is in the tree
		sim.reset()


func _apply_params() -> void:
	var n := sim.get_joint_count(0)
	for j in n:
		var t := float(j) / maxf(n - 1, 1)
		sim.set_joint_stiffness(0, j, stiffness * lerpf(1.0, tip_softness, t))
		sim.set_joint_drag(0, j, drag)
		sim.set_joint_radius(0, j, 0.002)
		sim.set_joint_gravity(0, j, 0.0)
		sim.set_joint_gravity_direction(0, j, Vector3.DOWN)


## The simulated poses back onto the glb's rigid stalk pieces.
func _copy_poses() -> void:
	# a low-pass on the shown pose: the slow swings pass, the fast tremble of the soft chain (at a run,
	# human: "flicando") is smoothed away. ~3 Hz cut; the swing itself is ~1 Hz.
	var k_s := 1.0 - exp(-smooth_hz * TAU * get_physics_process_delta_time())
	if _shown.size() != _nodes.size():
		_shown.clear()
		for k in _nodes.size():
			_shown.append(skeleton.get_bone_pose(k).basis.get_rotation_quaternion())
	for k in _nodes.size():
		var pose := skeleton.get_bone_pose(k)
		_shown[k] = (_shown[k] as Quaternion).slerp(pose.basis.get_rotation_quaternion(), k_s)
		_nodes[k].transform = Transform3D(Basis(_shown[k] as Quaternion).scaled(pose.basis.get_scale()), pose.origin)
	var rest := skeleton.get_bone_global_rest(3).origin - skeleton.get_bone_global_rest(0).origin
	var now := skeleton.get_bone_global_pose(3).origin - skeleton.get_bone_global_pose(0).origin
	_bend = rest.angle_to(now) if rest.length() > 1e-6 and now.length() > 1e-6 else 0.0
	_tip_off = skeleton.get_bone_global_pose(3).origin - skeleton.get_bone_global_rest(3).origin


## Physics tick, not _process: with physics interpolation on, global positions only change on physics ticks,
## so per-frame reads at a higher render rate saw stalls and jumps (velocity spikes: the jitter the human saw).
func _physics_process(delta: float) -> void:
	if sim == null or delta <= 0.0 or not is_inside_tree():
		return
	if _settle > 0.0 or get_tree().paused:  # just equipped, or in the customizer preview (it pauses the game): it holds still (human: "deixa ela parada quando a gente equipar")
		_settle -= delta
		_p = global_position
		_vs = Vector3.ZERO
		_v = Vector3.ZERO
		_started = true
		sim.reset()
		return
	var p := global_position
	if not _started:
		_p = p
		_v = Vector3.ZERO
		_vs = Vector3.ZERO
		_started = true
		sim.reset()
	var v := (p - _p) / delta
	if (p - _p).length() > 0.5:                        # a teleport (respawn, render scripts): no fling
		v = Vector3.ZERO
		_vs = Vector3.ZERO
		_v = Vector3.ZERO
		sim.reset()
	_p = p
	# smooth the velocity (~70 ms) before anything reads it: a soft, steady bend instead of a twitch
	var prev := _vs
	_vs = _vs.lerp(v, 1.0 - exp(-5.0 * delta))  # heavy smoothing: no tremble at a run (human)
	var a := ((_vs - prev) / delta).limit_length(25.0)
	_v = v
	# air: a pull against the travel (horizontal), growing with speed; its direction eases round too
	var hv := Vector3(_vs.x, 0.0, _vs.z)
	var pull := minf(hv.length() * air, air_max)
	if pull > 1e-3:
		# turn the pull round the vertical, slower the slower we go: tiny taps (and reversing) no longer flip it
		# in one frame, which flicked the ball (human: "flicando")
		var want := -hv.normalized()
		var ka := 1.0 - exp(-3.0 * delta * clampf(hv.length() / 0.6, 0.05, 1.0))
		var ad := lerp_angle(atan2(_dir.z, _dir.x), atan2(want.z, want.x), ka)
		_dir = Vector3(cos(ad), 0.0, sin(ad)) if Vector2(_dir.x, _dir.z).length() > 0.1 else want
	var n := sim.get_joint_count(0)
	for j in n:
		var t := float(j) / maxf(n - 1, 1)
		sim.set_joint_gravity(0, j, pull * (0.8 + 0.2 * t))  # even along the coil: it bends from the middle, not only the tip
		sim.set_joint_gravity_direction(0, j, _dir.normalized())
	# hops: the pivot squashes on the vertical acceleration (small ones ignored) and boings back softly
	if _pivot:
		var up := _pivot.global_basis.y.normalized()
		var ay := a.dot(up)
		ay = signf(ay) * maxf(absf(ay) - 3.0, 0.0)
		_sq_v += (140.0 * (clampf(-ay * hop_squash, -0.3, 0.3) - _sq) - 7.0 * _sq_v) * delta
		_sq = clampf(_sq + _sq_v * delta, -0.35, 0.35)
		var s := 1.0 + _sq
		_pivot.basis = Basis.from_scale(Vector3(1.0 / sqrt(s), s, 1.0 / sqrt(s)))


## Angle (rad) between the tip's direction and its rest direction, and the tip's offset from rest in the
## skeleton frame: read in _copy_poses (the modifier's result only exists during skeleton_updated). Tests.
func tip_bend() -> float:
	return _bend


func tip_offset() -> Vector3:
	return _tip_off
