extends SceneTree
## The robot's top from above-behind (bare RobotModel, studio light), a few screen icons:
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_top.gd -- out=<abs png>
const ICONS := [0, 2, 5]
const CROP := Vector2i(420, 360)


func _initialize() -> void:
	var out := "res://planos/prints/robo_modelo/topo.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var world := Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.9, 0.97)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.82, 0.95)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-55, 20, 0)
	key.light_energy = 1.5
	key.shadow_enabled = true
	world.add_child(key)
	var model := RobotModel.new()
	world.add_child(model)
	var cam := Camera3D.new()
	cam.fov = 30.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.05, 0.75), Vector3(0, 0.08, 0.0))
	var sheet := Image.create(CROP.x * ICONS.size(), CROP.y, false, Image.FORMAT_RGBA8)
	for k in ICONS.size():
		model.screen_mat.set_shader_parameter(&"icon", ICONS[k])
		model.screen_mat.set_shader_parameter(&"lit", 1.0)
		for i in 30:
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_region(Rect2i(img.get_size() / 2 - CROP / 2, CROP))
		sheet.blit_rect(c, Rect2i(Vector2i.ZERO, CROP), Vector2i(k * CROP.x, 0))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
