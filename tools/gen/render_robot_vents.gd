extends SceneTree
## The robot's rear exhaust vent (RobotModel.set_vent_heat, driven by DryerHeat while the Secador is
## on): a 3 x 1 strip seen from behind: cold, warming up (~0.5 s of Secador), hot (~3 s).
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_vents.gd -- out=<abs png>

const STEPS := [[false, 30], [true, 30], [true, 180]]  # [Secador on, frames held before the shot]
const CROP := Vector2i(520, 420)


func _initialize() -> void:
	var out := "res://planos/prints/robo_modelo/saidas_ar.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await process_frame
	var robot := room.robot
	room.hud.visible = false
	room.hud.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := room.camera
	var spot := Vector3(-1.6, 0, -1.9)
	var cy: float = (cam as Node3D).global_rotation.y
	var sheet := Image.create(CROP.x * STEPS.size(), CROP.y, false, Image.FORMAT_RGBA8)
	robot.product = &"secador"
	for k in STEPS.size():
		robot.forced_mop = STEPS[k][0]
		cam.distance = 0.95
		for i in STEPS[k][1]:
			robot.global_position = spot
			robot.velocity = Vector3.ZERO
			robot.wheel_open = false
			robot.set("_heading", cy + 0.3)  # back to the camera
			robot.rotation.y = cy + 0.3
			cam.set("_focus", spot)
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_size() / 2 - CROP / 2 + Vector2i(0, 30)
		sheet.blit_rect(img, Rect2i(c, CROP), Vector2i(k * CROP.x, 0))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
