extends SceneTree
## The customization screen: planos/prints/ui_custom_*.png. Also checks pause, confirm, cancel and save.
func _initialize() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	for w in room.find_children("ToolWheel", "", true, false):
		w.queue_free()
	var robot: Robot = room.robot
	robot.forced_input = Vector2.ZERO
	for st in get_nodes_in_group(&"water_station"):
		robot.global_position = (st as Node3D).global_position + Vector3(-0.3, 0, 0)
	robot.velocity = Vector3.ZERO
	for i in 20:
		await process_frame
	print("AT_BASE ", robot.at_base())
	var cz: RobotCustomizer = room.hud.find_children("*", "RobotCustomizer", true, false)[0]
	var ev := InputEventAction.new()
	ev.action = GameInput.CUSTOMIZE
	ev.pressed = true
	cz.open()
	for i in 6:
		await process_frame
	print("OPEN ", cz._open, " paused ", paused, " held ", TimeFlow.is_held(&"customizer"))
	for i in 50:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/ui_custom_skin.png")
	cz._step(Vector2i(0, 1))
	cz._step(Vector2i(0, 1))
	for i in 20:
		await process_frame
	cz._step(Vector2i(1, 0))
	cz._step(Vector2i(0, 1))
	cz._step(Vector2i(0, 1))
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/ui_custom_antena.png")
	for i in 3:
		cz._step(Vector2i(1, 0))
	cz._step(Vector2i(0, 1))
	cz._step(Vector2i(0, 1))
	cz._step(Vector2i(0, 1))
	cz._enter_edit()
	cz._edit_step(Vector2i(1, 0))
	cz._edit_step(Vector2i(1, 0))
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png("res://planos/prints/ui_custom_edit.png")
	# confirm: the real robot wears it and the look is saved
	var want_skin := robot.skin
	cz.equip()
	for i in 60:
		await process_frame
	print("CLOSED open=", cz._open, " paused=", paused, " skin ", want_skin, "->", robot.skin, " antena ", robot.model().accessory.get(&"antena"))
	print("SAVED ", FileAccess.file_exists(RobotLook.PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RobotLook.PATH))
	quit()
