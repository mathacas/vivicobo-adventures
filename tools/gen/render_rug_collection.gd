extends SceneTree
## The rug collector's rugs (Rug.make): every shape, every kind, the three piles, a thinner-bleached
## patch, clean (top-down orthographic) and one dirty row.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1600x900 -s res://tools/gen/render_rug_collection.gd -- dir=<abs folder>

const SHAPES := [&"retangular", &"quadrado", &"redondo", &"oval", &"s", &"nuvem", &"estrela", &"retangular"]
const KINDS := [&"persa", &"indiano", &"ingles", &"patinho", &"banheiro", &"felpudo", &"pano", &"kilim"]
const PILES := {&"persa": &"fino", &"indiano": &"fino", &"ingles": &"fino", &"patinho": &"fofo", &"banheiro": &"fofo", &"felpudo": &"alto", &"pano": &"fino", &"kilim": &"fino"}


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
	pm.size = Vector2(20, 12)
	floor_m.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.82, 0.72, 0.6)
	floor_m.material_override = fmat
	w.add_child(floor_m)
	# two rows of the 8 kinds over the 7 shapes; row 2 dirty, one with a thinner patch
	var rugs: Array[Rug] = []
	for row in 2:
		for i in 8:
			var k: StringName = KINDS[i]
			var spec := {"id": StringName("tapete_%d_%d" % [row, i]), "kind": k, "name": String(k), "shape": SHAPES[(i + row * 3) % 8], "pile": PILES[k], "size": 1.4}
			var r := Rug.make(spec)
			r.start_dirt = 0.55
			r.position = Vector3(-6.3 + i * 1.8, 0, -1.0 + row * 2.0)
			w.add_child(r)
			rugs.append(r)
	await process_frame
	for i in 8:
		rugs[i].fill_state(Color(0, -1, -1, -1))  # top row clean
	var ruined := rugs[9]
	for i in 20:
		ruined.ruin(ruined.global_position + Vector3(0.15 + i * 0.01, 0, 0.1), 0.17, 0.2)
	print("ruined_fraction ", ruined.ruined_fraction())
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.5
	cam.position = Vector3(0, 8, 2.2)
	cam.rotation_degrees = Vector3(-72, 0, 0)
	w.add_child(cam)
	cam.make_current()
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/tapetes_colecao.png")
	# the giant one (4.5 m) with its timing
	for r in rugs:
		r.queue_free()
	var t0 := Time.get_ticks_usec()
	var g := Rug.make({"id": &"gigante", "kind": &"persa", "name": "persa", "shape": &"retangular", "pile": &"fino", "size": 4.5})
	w.add_child(g)
	var t1 := Time.get_ticks_usec()
	print("PERF gigante ready %.1f ms res %s" % [(t1 - t0) / 1000.0, str(g._res)])
	cam.size = 5.2
	cam.position = Vector3(0, 8, 2.6)
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/tapete_gigante.png")
	print("shot")
	quit()
