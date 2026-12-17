extends SceneTree
## Shots of the Tiny Treats test corner (kitchen + bathroom) with the robot.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_house.gd -- dir=<abs folder>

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
	for s: Array in [["casa_cozinha", Vector3(-2.4, 0, -0.9), 5.4], ["casa_banheiro", Vector3(-3.3, 0, 0.3), 4.0], ["casa_mesa", Vector3(-2.4, 0, -1.55), 2.4], ["casa_debaixo", Vector3(-2.5, 0, -1.7), 3.2]]:
		robot.global_position = s[1]
		robot.velocity = Vector3.ZERO
		cam.set("_focus", robot.global_position)
		cam.distance = s[2]
		for i in 40:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/%s.png" % s[0])
		room.set_tt_pbr(false)
		for i in 3:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/%s_plano.png" % s[0])
		room.set_tt_pbr(true)
		print("shot ", s[0])
	quit()
