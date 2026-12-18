class_name SonarFx
extends Node3D
## The sonar's look (child of RobotScanner, no gameplay hook needed): when Robot._sonar_age restarts
## it lays the laser-green grid + ring overlay (sonar_pulse.gdshader) on the floor at the robot,
## clipped by walls and props (rays across the full circle). The dirt reveal itself stays in
## floor_clean / grass_blades (their sonar globals), recoloured to the same green.

const SHADER := preload("res://assets/shaders/sonar_pulse.gdshader")
const CLIP_N := 64            ## keep in sync with sonar_pulse.gdshader
const REACH := 2.0            ## floor_clean sonar_range
const RAY_HEIGHT := 0.06
const RAY_MASK := 1 | 4
const LIFE := 1.7             ## s the overlay stays

var robot: Robot
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _last_age := 100.0
var _marks: Array = []        ## [{spot, mesh, mat, arrive}] stuck things the ring is lighting up
const MARK_SHADER := preload("res://assets/shaders/sonar_mark.gdshader")
const MARK_HOLD := 3.2


func _ready() -> void:
	robot = get_parent().get_parent() as Robot
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"reach", REACH)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (REACH + 0.2) * 2.0
	_mesh = MeshInstance3D.new()
	_mesh.mesh = plane
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.top_level = true
	_mesh.visible = false
	add_child(_mesh)


func _process(_delta: float) -> void:
	if robot == null:
		return
	var age: float = robot.get(&"_sonar_age")
	if age < _last_age - 0.05:  # fired again
		_fire()
	_last_age = age
	_mat.set_shader_parameter(&"age", age)
	_mesh.visible = age < LIFE
	_tick_marks(age)


func _fire() -> void:
	var at := robot.global_position
	_mesh.global_transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.012, 0))
	var space := get_world_3d().direct_space_state
	var origin := at + Vector3(0, RAY_HEIGHT, 0)
	var clip := PackedFloat32Array()
	clip.resize(CLIP_N)
	var skip: Array[RID] = [robot.get_rid()]
	for i in CLIP_N:
		var ang := -PI + TAU * i / float(CLIP_N)
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir * (REACH + 0.2), RAY_MASK, skip))
		clip[i] = REACH + 1.0 if hit.is_empty() else origin.distance_to(hit["position"])
	_mat.set_shader_parameter(&"clip_r", clip)
	_mat.set_shader_parameter(&"color", RobotScanner.OK_COLOR)
	_mark_stuck(at, space, skip)
	_mesh.visible = true


## Stuck things (StuckSpot) in reach and in the open get a ring when the sonar ring arrives.
func _mark_stuck(at: Vector3, space: PhysicsDirectSpaceState3D, skip: Array[RID]) -> void:
	for m: Dictionary in _marks:
		(m.mesh as Node).queue_free()
	_marks.clear()
	var o := at + Vector3(0, RAY_HEIGHT, 0)
	for s: StuckSpot in get_tree().get_nodes_in_group(StuckSpot.GROUP):
		var d := Vector2(s.global_position.x - at.x, s.global_position.z - at.z).length()
		if d > REACH:
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, s.global_position + Vector3(0, RAY_HEIGHT, 0), RAY_MASK, skip))
		if not hit.is_empty() and o.distance_to(hit["position"]) < d - 0.05:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = MARK_SHADER
		mat.set_shader_parameter(&"hold", MARK_HOLD)
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE * maxf(s.radius * 2.0 + 0.2, 0.3)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		mi.global_position = s.global_position + Vector3(0, 0.02, 0)
		_marks.append({"spot": s, "mesh": mi, "mat": mat, "arrive": _arrive(d)})


## Same clock as sonar_front.gdshaderinc: age at which the ring reaches distance d.
static func _arrive(d: float) -> float:
	const ANT := 0.15
	const TRAVEL := 0.8
	const R0 := 0.2
	if d <= R0:
		return ANT
	var k := clampf((d - R0) / (REACH - R0), 0.0, 1.0)
	return ANT + TRAVEL * (1.0 - pow(1.0 - k, 1.0 / 3.0))


func _tick_marks(age: float) -> void:
	for i in range(_marks.size() - 1, -1, -1):
		var m: Dictionary = _marks[i]
		var t: float = age - m.arrive
		var alive := is_instance_valid(m.spot) and (m.spot as Node).is_in_group(StuckSpot.GROUP)
		if not alive or t > MARK_HOLD + 0.7:
			(m.mesh as Node).queue_free()
			_marks.remove_at(i)
			continue
		(m.mesh as MeshInstance3D).visible = t >= 0.0
		(m.mat as ShaderMaterial).set_shader_parameter(&"t", maxf(t, 0.0))
