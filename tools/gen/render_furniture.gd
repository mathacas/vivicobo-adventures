extends SceneTree
## Prints of the Blender furniture in fase 1 (assets/models/furniture): moveis_quarto.png (bed,
## nightstand, lit lamp), moveis_sala.png (sofa, TV rack), moveis_garagem.png (moving boxes),
## moveis_base.png (the dock with the robot on its round pad).
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_furniture.gd -- dir=<abs folder>

var robot: Robot
var cam: IsoCamera


func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var room: Node3D = load("res://scenes/levels/fase1.tscn").instantiate()
	root.add_child(room)
	for i in 20:
		await process_frame
	robot = room.robot
	cam = room.camera
	for act: StringName in InputMap.get_actions():  # real keys / pads never touch a render
		InputMap.action_erase_events(act)
	cam.target = null
	var dock: Vector3 = room.dock_pos
	# [name, focus, distance, robot spot]
	for s: Array in [
		["quarto", Vector3(4.4, 0.2, -3.2), 3.2, Vector3(3.6, 0, -2.6)],
		["sala", Vector3(-3.4, 0.3, 2.4), 5.6, Vector3(-2.6, 0, 1.0)],
		["garagem", Vector3(4.8, 0.2, 1.1), 2.6, Vector3(4.0, 0, 1.9)],
		["base", dock + Vector3(0, 0.15, 0), 2.0, dock],
	]:
		_hold(s[3], PI)
		cam.set("_focus", s[1])
		cam.distance = s[2]
		await _frames(60)
		_shot(dir + "/moveis_%s.png" % s[0])
	quit()


func _hold(p: Vector3, heading: float) -> void:
	robot.global_position = p
	robot.velocity = Vector3.ZERO
	robot.set(&"_heading", heading)
	robot.rotation.y = heading


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)
