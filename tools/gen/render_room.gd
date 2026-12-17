extends SceneTree
## Screenshots of the test room for review: the robot mows a strip of grass, mops a loop on the
## wood, then shots (wet wood close-up, grass close-up, wide).
## Needs a renderer: bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_room.gd -- dir=<abs folder>

func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var robot := room.robot
	var cam := room.camera
	# mow a strip through the tall grass
	await _drive(robot, Vector3(-1.15, 0, 2.5), [[Vector2(-1, 0), 90], [Vector2(0, -1), 20], [Vector2(1, 0), 90]], false)
	_snap_cam(cam, robot)
	for i in 30:
		await process_frame
	_shot(dir + "/grass_close.png")
	# vacuum only (no mop): the cleaned path should be crisp, the width of the robot
	await _drive(robot, Vector3(1.2, 0, 0.6), [[Vector2(1, 0), 60], [Vector2(0, 1), 25], [Vector2(-1, 0), 60]], false)
	_snap_cam(cam, robot)
	cam.distance = 2.4
	for i in 30:
		await process_frame
	_shot(dir + "/vacuum_trail.png")
	# mop a loop on the wood
	await _drive(robot, Vector3(-3.4, 0, -2.3), [[Vector2(1, 0), 70], [Vector2(0, 1), 40], [Vector2(-1, 0), 70], [Vector2(1, 0.4), 30]], true)
	_snap_cam(cam, robot)
	for i in 30:
		await process_frame
	_shot(dir + "/wet_close.png")
	cam.distance = 1.6
	for i in 20:
		await process_frame
	_shot(dir + "/robot_roxo.png")
	robot.set_skin(&"branco")
	for i in 5:
		await process_frame
	_shot(dir + "/robot_branco.png")
	robot.set_skin(&"roxo")
	# scan the oil on the asphalt (needs degreaser the robot does not have: "?")
	await _drive(robot, Vector3(-4.6, 0, 2.0), [[Vector2(1, 0), 12]], false)
	_face_biggest_stain(robot, 0.5)
	await process_frame
	_snap_cam(cam, robot)
	cam.distance = 2.6
	for i in 10:
		await process_frame
	robot.scanner.scan()
	for i in 70:
		await process_frame
	# freeze the pulse mid-sweep for the shot (the bubble is already up)
	var sc = robot.scanner
	sc._pulse.visible = true
	sc._pulse.global_transform = Transform3D(Basis(Vector3.UP, robot.rotation.y), robot.global_position + Vector3(0, 0.012, 0))
	sc._mat.set_shader_parameter(&"progress", 0.6)
	await process_frame
	await process_frame
	_shot(dir + "/scan.png")
	sc._mat.set_shader_parameter(&"grid_width", 0.3)
	await process_frame
	await process_frame
	_shot(dir + "/scan_fino.png")
	sc._mat.set_shader_parameter(&"grid_width", 0.5)
	sc._mat.set_shader_parameter(&"grid_polar", 0.0)
	await process_frame
	await process_frame
	_shot(dir + "/scan_reta.png")
	sc._mat.set_shader_parameter(&"grid_polar", 1.0)
	cam.distance = 9.0
	for i in 20:
		await process_frame
	_shot(dir + "/room_wide.png")
	quit()


func _drive(robot: Robot, from: Vector3, legs: Array, mop: bool) -> void:
	robot.global_position = from
	robot.velocity = Vector3.ZERO
	robot.forced_mop = mop
	robot.water = robot.water_max
	for leg: Array in legs:
		robot.forced_input = leg[0]
		for i in int(leg[1]):
			await physics_frame
	robot.forced_input = Vector2.ZERO
	robot.forced_mop = false


## Put the robot 0.5 m from the darkest stain of the patch it is on, facing it.
func _face_biggest_stain(robot: Robot, dist: float) -> void:
	var here := robot.global_position
	for patch: FloorPatch in robot.get_tree().get_nodes_in_group(FloorPatch.GROUP):
		if not patch.contains(here):
			continue
		var best := here
		var best_v := -1.0
		for ix in 40:
			for iz in 40:
				var q := patch.global_position + Vector3((ix + 0.5) / 40.0 - 0.5, 0, (iz + 0.5) / 40.0 - 0.5) * Vector3(patch.size.x, 0, patch.size.y) * 0.8
				var v := patch.sample(q).y
				if v > best_v:
					best_v = v
					best = q
		var dir := Vector3.FORWARD.rotated(Vector3.UP, robot.rotation.y)  # keep its heading
		robot.global_position = Vector3(best.x, here.y, best.z) - dir * dist
		return


func _snap_cam(cam: IsoCamera, robot: Robot) -> void:
	cam.distance = 3.2
	cam.set("_focus", robot.global_position)


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
