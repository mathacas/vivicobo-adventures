extends SceneTree
## The modular furniture in the game (Furniture: sofa_1/2/3/l, cama_solteiro/casal, beliche), each in another
## palette, plus the robot parked under the double bed. One wide shot.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_furniture_modular.gd -- out=<abs png>
const PIECES := [[&"sofa_1", &"menta"], [&"sofa_2", &"rosa"], [&"sofa_3", &"ceu"], [&"sofa_l", &"lavanda"],
	[&"cama_solteiro", &"pessego"], [&"cama_casal", &"noite"], [&"beliche", &"rosa"]]


func _initialize() -> void:
	var out := "res://planos/prints/moveis/modulares.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	for act: StringName in InputMap.get_actions():
		InputMap.action_erase_events(act)
	room.hud.visible = false
	room.hud.process_mode = Node.PROCESS_MODE_DISABLED
	var origin := Vector3(-30.0, 0.0, -30.0)   # far from the room: an empty floor of our own
	var floor_box := CSGBox3D.new()
	floor_box.size = Vector3(14, 0.1, 8)
	floor_box.position = origin + Vector3(0, -0.05, 0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.86, 0.78, 0.7)
	floor_box.material = fm
	room.add_child(floor_box)
	var x := -5.0
	for p: Array in PIECES:
		var body: StaticBody3D = room.call("_furniture", String(p[0]), origin + Vector3(x, 0, 0), 0.0, Furniture.shapes(p[0]))
		Furniture.apply_palette(body, Furniture.palette(p[1]))
		x += 1.65
	var robot := room.robot
	var cam := room.camera
	for i in 40:
		robot.global_position = origin + Vector3(x - 1.65 * 2.0, 0, 0.2)   # under the double bed
		robot.velocity = Vector3.ZERO
		cam.distance = 9.0
		cam.set("_focus", origin + Vector3(0, 0, 0))
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("shot ", out)
	quit()
