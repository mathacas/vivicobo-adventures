extends SceneTree
## HUD at the base (room overview) and in a room: planos/prints/hud_base.png, hud_room.png
func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	var robot: Robot = room.robot
	robot.forced_input = Vector2.ZERO
	robot.global_position = Vector3(1.0, 0.0, 1.0)
	for i in 30:
		await process_frame
	root.get_texture().get_image().get_region(Rect2i(0, 0, 420, 420)).save_png("res://planos/prints/hud_room.png")
	for st in get_nodes_in_group(&"water_station"):
		robot.global_position = (st as Node3D).global_position + Vector3(-0.1, 0, 0)
		robot.velocity = Vector3.ZERO
	for i in 30:
		await process_frame
	print("ATBASE ", robot.at_base())
	root.get_texture().get_image().get_region(Rect2i(0, 0, 420, 480)).save_png("res://planos/prints/hud_base.png")
	quit()
