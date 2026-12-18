class_name LostDrop
extends Node3D
## The delivery zone for lost-and-found (ContractCatalog modifier "achados", human 18/12): a low square
## pad NEXT TO the dock, in the DockPad style, with one dashed slot outline per wanted
## item. The robot drives over it to drop what it carries; vacuuming an item back up takes it out. On
## delivery the payout and the ✓/✗ reveal read what is in it. No collision: the robot just rolls on.
## Disney: the pad dips when an item lands (spring, overshoot), the item pops in with squash and stretch,
## and the slot lights up; while the robot carries something the rim pulses (it "calls" the item).
##   LostDrop.attach_next_to(station, slots) -> LostDrop   (picks the side with more room)
##   accept(item) -> bool   snaps a carried item (meta "lost_id") into the next free slot; false if full
##   release(item)          takes it out again (the caller re-parents it, e.g. onto the robot)
##   items() -> Array[StringName], has(id) -> bool, contains_point(world) -> bool, is_full()
##   set_calling(bool)      the carry logic says when the robot holds an item

const GROUP := &"lost_drop"
const SIZE := Vector2(0.44, 0.44)     ## m, square (human)
const GAP := 0.08                     ## m between the dock pad edge and this pad
const MAX_SLOTS := 4

var slots := 2
var _held: Array[Node3D] = []
var _fill: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _mat: ShaderMaterial
var _vis: Node3D
var _dip := 0.0
var _dip_v := 0.0
var _pop := 0.0
var _calling := false
var _call_k := 0.0


## A pad beside `station`'s DockPad, on whichever side (left/right of the dock) has more floor before a wall.
static func attach_next_to(station: Node3D, n_slots := 2) -> LostDrop:
	var z := LostDrop.new()
	z.name = "LostDrop"
	z.slots = clampi(n_slots, 1, MAX_SLOTS)
	station.add_child(z)
	# try the four sides of the dock (long side against it), keep the first whose footprint (plus a margin)
	# touches nothing solid: walls, furniture
	var cands := [[Vector3.RIGHT, 0.0], [Vector3.LEFT, 0.0], [Vector3.BACK, PI * 0.5], [Vector3.FORWARD, PI * 0.5]]
	for c: Array in cands:
		var along: float = SIZE.x if c[1] == 0.0 else SIZE.y
		var off: float = DockPad.PAD_R + GAP + along * 0.5
		z.position = (c[0] as Vector3) * off
		z.rotation.y = c[1]
		if not station.is_inside_tree() or _free(z):
			break
	return z


## True when the pad footprint (8 cm margin, 2-30 cm up) overlaps no solid body.
static func _free(z: LostDrop) -> bool:
	var space := z.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE.x + 0.16, 0.28, SIZE.y + 0.16)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(z.global_basis, z.global_position + Vector3(0, 0.16, 0))
	q.collision_mask = 0xFFFFFFFF
	for hit: Dictionary in space.intersect_shape(q, 8):
		if not (hit.collider is Robot):
			return false
	return true


func _ready() -> void:
	add_to_group(GROUP)
	_vis = Node3D.new()
	add_child(_vis)
	var col := DockPad.DEFAULT_COLOR
	var r := get_tree().get_first_node_in_group(&"robot") as Robot
	if r and r.model():
		col = r.model().body.color  # the robot's Cor 1 rim (human), followed live in _process
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://assets/shaders/lost_drop.gdshader")
	_mat.set_shader_parameter(&"body_color", col)
	_mat.set_shader_parameter(&"size", SIZE)
	_mat.set_shader_parameter(&"slots", slots)
	var q := PlaneMesh.new()
	q.size = SIZE
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _mat
	mi.position = Vector3(0, 0.004, 0)  # a hair above the floor, under the robot's skirt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis.add_child(mi)


func set_calling(on: bool) -> void:
	_calling = on


func items() -> Array[StringName]:
	var out: Array[StringName] = []
	for it in _held:
		out.append(StringName(it.get_meta(&"lost_id", &"")))
	return out


func has(id: StringName) -> bool:
	return id in items()


func is_full() -> bool:
	return _held.size() >= slots


## Whether a world point is on the pad (the carry logic drops when the robot centre enters it).
func contains_point(world: Vector3) -> bool:
	var l := to_local(world)
	return absf(l.x) <= SIZE.x * 0.5 and absf(l.z) <= SIZE.y * 0.5


func accept(item: Node3D) -> bool:
	if is_full() or item in _held:
		return false
	var i := _held.size()
	_held.append(item)
	var gt := item.global_transform
	if item.get_parent():
		item.get_parent().remove_child(item)
	_vis.add_child(item)
	item.global_transform = gt
	var target := _slot_pos(i)
	# pop in: up and over on an arc, land with a squash (Disney), then the pad dips
	var tw := create_tween()
	tw.tween_property(item, "position", target + Vector3(0, 0.08, 0), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(item, "position", target, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(item, "scale", Vector3(1.25, 0.7, 1.25), 0.06)
	tw.tween_property(item, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_dip_v -= 1.6
		_pop = 1.0)
	return true


func release(item: Node3D) -> void:
	var i := _held.find(item)
	if i < 0:
		return
	_held.remove_at(i)
	for j in _held.size():  # the rest slide left to close the gap
		create_tween().tween_property(_held[j], "position", _slot_pos(j), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _slot_pos(i: int) -> Vector3:
	# a 2 x 2 grid of slots (1-2 slots sit on the middle row)
	var cell := (SIZE.x - 0.08) * 0.5
	var cols := 1 if slots == 1 else 2
	var rows := 1 if slots <= 2 else 2
	var cx := (float(i % 2) - (cols - 1) * 0.5) * cell
	var cz := (float(i / 2) - (rows - 1) * 0.5) * cell
	return Vector3(cx, 0.012, cz)


func _process(delta: float) -> void:
	var r := get_tree().get_first_node_in_group(&"robot") as Robot
	if r and r.model():
		_mat.set_shader_parameter(&"body_color", r.model().body.color)  # follows the robot's colour live
	for i in MAX_SLOTS:
		var want := 1.0 if i < _held.size() else 0.0
		_fill[i] = lerpf(_fill[i], want, 1.0 - exp(-8.0 * delta))
	_call_k = lerpf(_call_k, 1.0 if _calling and not is_full() else 0.0, 1.0 - exp(-6.0 * delta))
	_pop = maxf(_pop - delta * 2.5, 0.0)
	# spring dip: under-damped, one soft overshoot
	_dip_v += (-180.0 * _dip - 11.0 * _dip_v) * delta
	_dip += _dip_v * delta
	_vis.scale = Vector3(1.0 - _dip * 0.15, 1.0 + _dip, 1.0 - _dip * 0.15)
	_mat.set_shader_parameter(&"filled", _fill)
	_mat.set_shader_parameter(&"calling", _call_k)
	_mat.set_shader_parameter(&"pop", _pop)
