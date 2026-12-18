extends SceneTree
## The giant serpente (Seu Orlando's showcase): a ~30 m composed runner, ~1.8 robot widths wide, snaking
## through a house-sized route. Prints the build time and GPU frame time (with / without the rug), a game-camera
## shot (IsoCamera's yaw / pitch / distance / fov) and a top-down overview into dir=.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1600x900 -s res://tools/gen/render_serpente_gigante.gd -- dir=<abs folder>

const ROUTE := [  # world xz: in from the hall, round the living room, down the corridor, into the study
	Vector2(-7, -5), Vector2(-2, -5.4), Vector2(2, -4.6), Vector2(5.5, -3), Vector2(6, 0.5), Vector2(3.5, 2.2),
	Vector2(0, 1.4), Vector2(-3.5, 0.4), Vector2(-6.2, 2), Vector2(-5.6, 5.2), Vector2(-1.5, 6.2), Vector2(3, 5.6),
	Vector2(7, 6.4),
]


func _initialize() -> void:
	var dir := "res://planos/prints"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.47, 0.36, 0.93)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.82, 0.95)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 16)
	floor_m.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.72, 0.56, 0.42)
	floor_m.material_override = fmat
	w.add_child(floor_m)
	var bot := MeshInstance3D.new()  # a robot-sized puck for scale
	var cy := CylinderMesh.new()
	cy.top_radius = Robot.RADIUS
	cy.bottom_radius = Robot.RADIUS
	cy.height = 0.09
	bot.mesh = cy
	w.add_child(bot)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.make_current()
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_game_cam(cam, Vector3(0, 0, 1.4))
	var gpu0 := await _gpu_ms()
	var t0 := Time.get_ticks_usec()
	var route: Array = []
	for q: Vector2 in ROUTE:
		route.append(q * 0.7)  # ~32 m along the curve
	var r := Rug.make({"id": &"serpente_orlando", "kind": &"liso", "shape": &"serpente", "width": 0.6, "path": route, "preset": &"classico_azul"})
	w.add_child(r)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	await process_frame
	r.fill_state(Color(0, -1, -1, -1))
	var total := 0.0
	for i in range(1, r._s_pts.size()):
		total += r._s_pts[i].distance_to(r._s_pts[i - 1])
	var gpu1 := await _gpu_ms()
	print("serpente: %.1f m, %d pts (%.2f m apart), width %.2f m, box %s, mask %s (%.0f texels/m), build %.0f ms, gpu %.2f -> %.2f ms" % [
		total, r._s_pts.size(), total / (r._s_pts.size() - 1), r._s_hw * 2.0, r.size, r._res, r._tpm, build_ms, gpu0, gpu1])
	for spot: Vector3 in [Vector3(0, 0, 1.4), Vector3(-4.13, 0, 2.52)]:
		bot.position = spot + Vector3(0, 0.045, 0)
		_game_cam(cam, spot)
		for k in 20:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/serpente_gigante_%s.png" % ("sala" if spot.x == 0 else "curva"))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.position = Vector3(0, 20, 0.6)
	cam.size = 10.5
	for k in 20:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/serpente_gigante_planta.png")
	print("shot")
	quit()


## IsoCamera's framing (yaw 45, pitch -42, distance 5.4, fov 28) looking at a floor point.
func _game_cam(cam: Camera3D, at: Vector3) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 28.0
	var b := Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(45.0), 0))
	cam.global_transform = Transform3D(b, at + b.z * 5.4)


func _gpu_ms() -> float:
	var vp := root.get_viewport_rid()
	var acc := 0.0
	for k in 40:
		await process_frame
		if k >= 20:
			acc += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return acc / 20.0
