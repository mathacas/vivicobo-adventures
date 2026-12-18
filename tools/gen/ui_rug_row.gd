extends SceneTree
func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	var robot: Robot = room.robot
	var rugs := get_nodes_in_group(Rug.GROUP)
	print("RUGS ", rugs.size())
	for r: Rug in rugs:
		robot.global_position = r.global_position + Vector3(0, 0.1, 0)
		break
	robot.velocity = Vector3.ZERO
	for i in 90:
		await process_frame
	room.hud.get_viewport().get_texture().get_image().get_region(Rect2i(0, 0, 460, 330)).save_png("res://planos/prints/ui_rug_row.png")
	quit()
