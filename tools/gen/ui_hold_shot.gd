extends SceneTree
func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	var robot: Robot = room.robot
	for st in get_nodes_in_group(&"water_station"):
		robot.global_position = (st as Node3D).global_position + Vector3(-0.3, 0, 0)
	var cz: RobotCustomizer = room.hud.find_children("*", "RobotCustomizer", true, false)[0]
	cz.open()
	for i in 10:
		await process_frame
	print("DBG0 ", cz._cat, " ", cz._gmode)
	cz._step(Vector2i(0, 1))
	cz._accept()
	cz._step(Vector2i(1, 0)); cz._step(Vector2i(0, 1)); cz._step(Vector2i(1, 0))
	cz._accept()
	print("DBG ", cz._cat, " ", cz._gmode, " ", cz._crow, " ", cz._gcell)
	for i in 30:
		await process_frame
	root.get_texture().get_image().get_region(Rect2i(0, 60, 1280, 660)).save_png("res://planos/prints/ui_hold.png")
	quit()
