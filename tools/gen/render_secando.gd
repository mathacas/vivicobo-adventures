extends SceneTree
## Rug tiers while drying (human): dry / soaked with water / soaped on the wet part, the robot drying
## on the wet/dry edge (its warm glow must not hide the boundary).
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_secando.gd -- dir=<abs folder>

func _initialize() -> void:
	var dir := "res://planos/prints/tapetes"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	var rug: Rug
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		if r.round_rug:
			rug = r
	var robot: Robot = room.robot
	var cam: IsoCamera = room.camera
	var mark := Node3D.new()
	room.add_child(mark)
	mark.global_position = rug.global_position
	cam.target = mark
	cam.distance = 2.4
	rug.fill_state(Color(0.35, 0, 0, 0))
	# left half soaked with water; a soap stripe across the soaked part
	var h := rug.size * 0.5
	var z := -h.y
	while z <= h.y:
		var x := -h.x
		while x <= 0.0:
			var q := rug.to_global(Vector3(x, 0, z))
			rug.rinse(q, 0.12, 1.0)
			if absf(z) < 0.2:
				rug.add_soap(q, 0.12, 0.6)
			x += 0.06
		z += 0.06
	robot.items[&"suspensao"] = true
	robot.global_position = rug.to_global(Vector3(0.0, 0, 0.45))
	robot.velocity = Vector3.ZERO
	robot.product = &"secador"
	robot.forced_mop = true
	for i in 45:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/tapete_secando.png")
	print("shot")
	quit()
