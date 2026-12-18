class_name LostCarry
extends Node3D
## Lost and found (ContractCatalog modifier "achados", planos/decisoes.md "Contratos novos" D): the robot
## vacuums a lost item (or a look-alike decoy) and it sticks on top of it with a sparkle; driving the robot
## centre onto the LostDrop pad drops everything it carries (LostDrop.accept); vacuuming an item on the pad
## takes it back (LostDrop.release) and the robot carries it again (it drops only after leaving the pad).
##   LostCarry.attach(level)   (CleanRewards does it when the contract has lost items)
## Items: any Node3D in group ITEM_GROUP with meta "lost_id" (house-gen places the wanted ones and the decoys).
## Carried items ride a spring above the robot (follow-through when it turns or stops: Disney), stacked.

const ITEM_GROUP := &"lost_item"
const REACH := 0.06        ## m past the robot rim: the nozzle catches an item this close
const RIDE_H := 0.16       ## m above the robot origin, the first item
const STACK := 0.035       ## m between stacked items
const K := 260.0           ## ride spring
const C := 18.0

var robot: Node3D          ## the Robot (anything with `suctioning` and a position works: tests)
var _carried: Array[Node3D] = []
var _vel: Array[Vector3] = []
var _on_pad := {}          ## item -> true while it lies on the pad
var _latch := false        ## took something back on the pad: no drop until the robot leaves it


static func attach(level: Node) -> LostCarry:
	var c := LostCarry.new()
	c.name = "LostCarry"
	level.add_child(c)
	return c


func carried() -> Array[Node3D]:
	return _carried.duplicate()


func _physics_process(delta: float) -> void:
	if robot == null or not is_instance_valid(robot):
		robot = get_tree().get_first_node_in_group(&"robot") as Node3D
		if robot == null:
			return
	var drop := get_tree().get_first_node_in_group(LostDrop.GROUP) as LostDrop
	var rp := robot.global_position
	var in_zone := drop != null and drop.contains_point(rp)
	if not in_zone:
		_latch = false
	if bool(robot.get(&"suctioning")):
		var reach := Robot.RADIUS + REACH
		for n: Node in get_tree().get_nodes_in_group(ITEM_GROUP):
			var it := n as Node3D
			if it == null or it in _carried:
				continue
			var d := Vector2(it.global_position.x - rp.x, it.global_position.z - rp.z).length()
			if d > reach:
				continue
			if _on_pad.has(it):
				if drop:
					drop.release(it)
				_on_pad.erase(it)
				_latch = true
			_pick(it)
	if in_zone and not _latch and not _carried.is_empty():
		for it: Node3D in _carried.duplicate():
			var i := _carried.find(it)
			if drop.accept(it):  # it re-parents the item onto the pad and pops it into a slot
				_carried.remove_at(i)
				_vel.remove_at(i)
				_on_pad[it] = true
	if drop:
		drop.set_calling(not _carried.is_empty())
	_ride(rp, delta)


## Sticks an item on top of the robot: a squash-and-stretch pop and a little burst of sparkles.
func _pick(it: Node3D) -> void:
	var gt := it.global_transform
	if it.get_parent():
		it.get_parent().remove_child(it)
	add_child(it)
	it.global_transform = gt
	_carried.append(it)
	_vel.append(Vector3.ZERO)
	var tw := it.create_tween()
	tw.tween_property(it, "scale", Vector3(1.35, 0.65, 1.35), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(it, "scale", Vector3(0.85, 1.2, 0.85), 0.08)
	tw.tween_property(it, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var s := CleanSparkles.new()
	s.count = 10
	s.star_size = 0.025
	s.area = Vector2(0.25, 0.25)
	add_child(s)
	s.global_position = gt.origin + Vector3(0, 0.05, 0)


## The stack follows the robot on a spring (lags, overshoots and settles), each item a bit looser.
func _ride(rp: Vector3, delta: float) -> void:
	for i in _carried.size():
		var it := _carried[i]
		if not is_instance_valid(it):
			continue
		var target := rp + Vector3(0, RIDE_H + STACK * i, 0)
		var k := K / (1.0 + i * 0.35)
		var a := (target - it.global_position) * k - _vel[i] * C
		_vel[i] += a * delta
		it.global_position += _vel[i] * delta
		it.rotate_y(delta * 1.2)
