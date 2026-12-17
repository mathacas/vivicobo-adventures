extends SceneTree
## X-ray check: robot next to the table (no cut) and under it (cut). raio_x_fora.png / raio_x_baixo.png
func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var r := room.robot
	var cam := room.camera
	cam.distance = 3.2
	for spot in [["raio_x_fora", Vector3(-2.4, 0, -0.95)], ["raio_x_baixo", Vector3(-2.4, 0, -1.55)]]:
		r.global_position = spot[1]
		cam.set("_focus", spot[1])
		for i in 40:
			await physics_frame
		root.get_texture().get_image().save_png(dir + "/%s.png" % spot[0])
	quit()
