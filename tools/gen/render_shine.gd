extends SceneTree
## Completion celebration check: vacuums a whole patch (Tábuas) in code, then shots of the shine
## sweep + sparkles mid-way (limpo_1.png, limpo_2.png).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_shine.gd -- dir=<abs folder>

func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var cam := room.camera
	cam.target = null
	room.robot.global_position = Vector3(0, -5, 0)
	var patch: FloorPatch = null
	for p: FloorPatch in get_nodes_in_group(&"floor_patch"):
		if p.name.ends_with("Planks037A"):
			patch = p
	cam.set("_focus", patch.global_position)
	cam.distance = 4.0
	for i in 20:
		await process_frame
	var c := patch.global_position
	for pass_i in 3:
		for zi in 24:
			for xi in 24:
				if not patch.done:
					patch.clean(c + Vector3(-1.0 + xi * 0.087, 0, -1.0 + zi * 0.087), 0.17, 1.0, true, 1.0, FloorPatch.clock())
	print("done ", patch.done, " frac ", patch.clean_fraction())
	for i in 22:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/limpo_1.png")
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/limpo_2.png")
	quit()
