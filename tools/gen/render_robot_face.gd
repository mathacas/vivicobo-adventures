extends SceneTree
## The face / front accessories on a bare RobotModel (studio light, no level): one tile per look.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1280x720 -s res://tools/gen/render_robot_face.gd -- out=<abs png>
const LOOKS := [
	{&"oculos": &"sol", &"bigode": &"classico", &"frente": &"gravata"},
	{&"oculos": &"redondo", &"bigode": &"classico"},
	{&"oculos": &"natacao"},
	{&"chapeu": &"bone_aba", &"oculos": &"sol", &"frente": &"gravata"},
]
const CROP := Vector2i(400, 330)


func _initialize() -> void:
	var out := "res://planos/prints/acessorios/rosto.png"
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
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-45, 30, 0)
	key.light_energy = 1.6
	key.shadow_enabled = true
	world.add_child(key)
	var model := RobotModel.new()
	world.add_child(model)
	var cam := Camera3D.new()
	cam.fov = 34.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0.35, 0.5, -1.15), Vector3(0, 0.07, -0.04))
	var sheet := Image.create(CROP.x * LOOKS.size(), CROP.y, false, Image.FORMAT_RGBA8)
	for k in LOOKS.size():
		for s: StringName in RobotModel.ACCESSORIES:
			model.set_accessory(s, LOOKS[k].get(s))
		for i in 40:
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var c := img.get_region(Rect2i(img.get_size() / 2 - CROP / 2, CROP))
		sheet.blit_rect(c, Rect2i(Vector2i.ZERO, CROP), Vector2i(k * CROP.x, 0))
	sheet.save_png(out)
	print("sheet ", out)
	quit()
