extends SceneTree
## Wax look check (human): a wax strip on the "Cantinho da cera" floor, its right half polished, the
## polisher crossing the wax edge (smudge), and the carried-wax tail running out on bare wood.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_cera.gd -- dir=<abs folder>

func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	var patch: FloorPatch
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.wants_wax() and p.display_name == "Cantinho da cera":
			patch = p
	var c := patch.global_position
	var robot: Robot = room.robot
	robot.global_position = c + Vector3(6, 0, 6)
	var mark := Node3D.new()
	room.add_child(mark)
	mark.global_position = c
	var cam: IsoCamera = room.camera
	cam.target = mark
	cam.distance = 2.6
	# a strip of wax, the robot's width, 1.4 m long
	for i in 29:
		patch.wax(c + Vector3(-0.7 + i * 0.05, 0, 0), Robot.RADIUS, 1.0)
	# polish the right half, crossing the strip's side edges and its right end (smudge)
	for i in 16:
		patch.polish(c + Vector3(i * 0.05, 0, 0.12), RobotPolishSkirt.RADIUS)
		patch.polish(c + Vector3(i * 0.05, 0, -0.12), RobotPolishSkirt.RADIUS)
	# leaving the wax: the carried wax runs out along the path
	for i in 12:
		patch.smear_polish(c + Vector3(0.75 + i * 0.05, 0, 0), RobotPolishSkirt.RADIUS, 1.0 - i / 12.0)
	for i in 50:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/cera_estados.png")
	print("shot")
	quit()
