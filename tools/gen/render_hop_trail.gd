extends SceneTree
## The run trail through a hop: planos/prints/trail_hop.png (mid-air) and prints the trail's max rise.
func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	var robot: Robot = room.robot
	robot.forced_run = true
	robot.forced_input = Vector2(0, -1)
	robot.items[&"suspensao"] = true
	var maxy := 0.0
	var shot := false
	for i in 140:
		await process_frame
		if i == 50:
			robot.hop()
		var ys := 0.0
		for p in robot.trail._pts:
			ys = maxf(ys, (p[0] as Vector3).y)
		maxy = maxf(maxy, ys)
		if robot.is_hopping() and robot.visual_lift() > 0.03 and not shot and i > 50:
			shot = true
			root.get_texture().get_image().get_region(Rect2i(340, 160, 600, 400)).save_png("res://planos/prints/trail_hop.png")
	print("TRAIL max point y ", maxy, " (flat = 0.05)")
	quit()
