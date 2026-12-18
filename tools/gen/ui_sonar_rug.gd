extends SceneTree
## Sonar look frames (planos/prints/ui_sonar_*.png): anticipation, burst, open, fade; near a wall.
func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	var robot: Robot = room.robot
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	robot.forced_input = Vector2.ZERO
	robot.global_position = Vector3(0.0, 0.0, 2.55) + Vector3(0.9, 0, 0.0)
	robot.velocity = Vector3.ZERO
	room.camera.set("_focus", robot.global_position)
	for i in 30:
		await process_frame
	robot._try_sonar()
	var f := 0
	for t in [8, 14, 30, 60, 90]:
		while f < t:
			await process_frame
			f += 1
		var img := root.get_texture().get_image()
		var c := Vector2i(img.get_size() / 2)
		img.get_region(Rect2i(c.x - 330, c.y - 250, 660, 420)).save_png("res://planos/prints/ui_sonar_rug_%d.png" % t)
	print("shot sonar")
	quit()
