extends SceneTree
## Aspirar (Água + SQUARE) cost: robot physics time per frame over dust, square off vs held.
##   bash tools/gpc/qa/godot.sh --headless --fixed-fps 60 -s res://tools/tests/perf_aspirar.gd
## Prints "ASPIRAR: off X ms, on Y ms" (mean robot _physics_process time).

const FRAMES := 90


func _initialize() -> void:
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await physics_frame
	var robot: Robot = room.robot
	var spot := Vector3.ZERO
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.grass or p.done:
			continue
		for y in 20:
			for x in 20:
				var q := p.global_position + Vector3((x / 19.0 - 0.5) * p.size.x * 0.6, 0, (y / 19.0 - 0.5) * p.size.y * 0.6)
				if spot == Vector3.ZERO and p.sample(q, 0.0).x > 0.6:
					spot = q
	robot.product = &"agua"
	var off := await _measure(robot, spot, false)
	var on := await _measure(robot, spot + Vector3(0.6, 0, 0), true)
	print("ASPIRAR: off %.2f ms, on %.2f ms (robot physics, mean of %d frames)" % [off, on, FRAMES])
	quit(0)


func _measure(robot: Robot, at: Vector3, square: bool) -> float:
	robot.forced_scrub = square
	var total := 0
	for i in FRAMES:
		robot.global_position = at + Vector3(0.004 * i, 0, 0)
		robot.velocity = Vector3.ZERO
		var t0 := Time.get_ticks_usec()
		robot._physics_process(1.0 / 60.0)
		total += Time.get_ticks_usec() - t0
		await physics_frame
	robot.forced_scrub = false
	return total / 1000.0 / FRAMES
