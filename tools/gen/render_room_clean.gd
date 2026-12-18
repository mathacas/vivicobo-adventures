extends SceneTree
## Kitchen floor shots of the CLEAN state (every dirt layer wiped) to judge the tile set itself.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_kitchen_clean.gd -- dir=<abs folder>

func _initialize() -> void:
	var dir := "res://planos/prints"
	var room_name := "Cozinha"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("room="):
			room_name = a.substr(5)
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: Node3D = load("res://scenes/levels/fase1.tscn").instantiate()
	root.add_child(room)
	for i in 30:
		await process_frame
	var kitchen: FloorPatch = null
	for p: FloorPatch in get_nodes_in_group(&"floor_patch"):
		if p.display_name == room_name:
			kitchen = p
	var c := kitchen.global_position
	var step := 0.12
	var x := -kitchen.size.x * 0.5
	while x <= kitchen.size.x * 0.5:
		var z := -kitchen.size.y * 0.5
		while z <= kitchen.size.y * 0.5:
			kitchen.clean(c + Vector3(x, 0, z), 0.2, 1.0, true, 1.0)
			z += step
		x += step
	var cam: IsoCamera = room.camera
	cam.target = null
	cam.pitch_deg = -42.0
	cam.yaw_deg = 45.0
	for s: Array in [[room_name + "_limpo", c, 5.4], [room_name + "_limpo_perto", c, 2.4]]:
		room.robot.global_position = s[1]
		cam._focus = s[1]
		cam.distance = s[2]
		for i in 70:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/" + s[0] + ".png")
	quit()
