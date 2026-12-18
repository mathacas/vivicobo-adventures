extends SceneTree
## The rug collector's rugs (Rug.make): every shape, every kind, the three piles, a thinner-bleached
## patch, clean (top-down orthographic) and one dirty row.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1600x900 -s res://tools/gen/render_rug_collection.gd -- dir=<abs folder>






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
	# row 1: the classic kinds; row 2: the new designs (gingham, checker, geometric, organic, memphis,
	# waves); row 3: other colourways of the same designs (Rug.make spec.palette)
	var rugs: Array[Rug] = []
	var layout := [
		[&"persa", &"retangular", 0], [&"indiano", &"retangular", 0], [&"ingles", &"quadrado", 0], [&"banheiro", &"oval", 1], [&"banheiro", &"redondo", 0], [&"felpudo", &"retangular", 0], [&"pano", &"retangular", 1],
		[&"kilim", &"retangular", 0], [&"quadriculado", &"coracao", 0], [&"xadrez", &"quadrado", 0], [&"geometrico", &"retangular", 0], [&"organico", &"redondo", 0], [&"memphis", &"bolha", 0], [&"ondas", &"oval", 0],
		[&"estrela_cruz", &"quadrado", 0], [&"greca", &"retangular", 0], [&"persa", &"oval", 1], [&"banheiro", &"nuvem", 2], [&"felpudo", &"retangular", 2], [&"memphis", &"quadrado", 2], [&"kilim", &"retangular", 1],
	]
	for i in layout.size():
		var e: Array = layout[i]
		var k: StringName = e[0]
		var pile: StringName = &"fofo" if k in [&"banheiro", &"felpudo"] else &"fino"
		var spec := {"id": StringName("tapete_%d" % i), "kind": k, "name": String(k), "shape": e[1], "pile": pile, "size": 1.5, "palette": e[2]}
		var r := Rug.make(spec)
		r.position = Vector3(-5.4 + (i % 7) * 1.8, 0, -2.6 + (i / 7) * 1.8)
		w.add_child(r)
		rugs.append(r)
	await process_frame
	for r in rugs:
		r.fill_state(Color(0, -1, -1, -1))  # clean: the designs
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 7.4
	cam.position = Vector3(0, 8, 1.75)
	cam.rotation_degrees = Vector3(-72, 0, 0)
	w.add_child(cam)
	cam.make_current()
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/tapetes_colecao.png")
	# the hallway serpente (size = its length along the curve) with wave stripes that follow it, and a
	# zigue-zague runner
	for r in rugs:
		r.queue_free()
	var t0 := Time.get_ticks_usec()
	var g := Rug.make({"id": &"serpente", "kind": &"ondas", "name": "ondas", "shape": &"serpente", "pile": &"fino", "size": 11.0, "bends": 4})
	g.position = Vector3(0, 0, -0.4)
	w.add_child(g)
	var t1 := Time.get_ticks_usec()
	print("PERF serpente ready %.1f ms box %s res %s" % [(t1 - t0) / 1000.0, str(g.size), str(g._res)])
	var z := Rug.make({"id": &"zz", "kind": &"greca", "name": "greca", "shape": &"zigue_zague", "pile": &"fino", "size": 4.2, "palette": 0})
	z.position = Vector3(-2.6, 0, 2.6)
	w.add_child(z)
	var s2 := Rug.make({"id": &"s2", "kind": &"memphis", "name": "memphis", "shape": &"serpentina", "pile": &"fino", "size": 4.2, "palette": 2})
	s2.position = Vector3(2.6, 0, 2.6)
	w.add_child(s2)
	await process_frame
	for r: Rug in [g, z, s2]:
		r.fill_state(Color(0, -1, -1, -1))
	cam.size = 7.4
	cam.position = Vector3(0, 8, 2.9)
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/tapete_serpente.png")
	print("shot")
	quit()
