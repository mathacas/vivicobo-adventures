extends SceneTree
## The classic rug family (Rug kinds aneis .. florzinha: the menu's white-and-blue rings, the hallway runner's
## diamonds, and siblings in the same spirit) in several colourways, and the wavy runners (regular waves,
## square or round ends), and the rug composer (tapetes_v3.png), top-down; prints into dir=.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1600x900 -s res://tools/gen/render_rug_variants.gd -- dir=<abs folder>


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
	pm.size = Vector2(24, 14)
	floor_m.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.82, 0.72, 0.6)
	floor_m.material_override = fmat
	w.add_child(floor_m)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-72, 0, 0)
	w.add_child(cam)
	cam.make_current()
	# sheet 1: rings (row 1), diamond runners (row 2), siblings (row 3): [kind, shape, size, palette]
	var sheet1 := [
		[&"aneis", &"redondo", 1.3, 0], [&"aneis", &"redondo", 1.3, 2], [&"aneis", &"oval", 1.6, 7], [&"aneis", &"redondo", 1.3, 3], [&"aneis", &"quadrado", 1.3, 5],
		[&"losangos", &"corredor", 2.1, 1], [&"losangos", &"corredor", 2.1, 4], [&"losangos", &"corredor", 2.1, 6], [&"losangos", &"retangular", 1.8, 5], [&"losangos", &"corredor", 2.1, 2],
		[&"bolinhas", &"redondo", 1.3, 0], [&"listras", &"corredor", 2.1, 3], [&"ondinha", &"oval", 1.7, 6], [&"trelica", &"quadrado", 1.3, 1], [&"florzinha", &"redondo", 1.3, 5],
	]
	var rugs := _place(w, sheet1, func(i: int) -> Vector3: return Vector3(-4.8 + (i % 5) * 2.4, 0, -2.2 + (i / 5) * 2.2))
	await process_frame
	for r in rugs:
		r.fill_state(Color(0, -1, -1, -1))
	cam.size = 8.4
	cam.position = Vector3(0, 8, 2.6)
	for k in 30:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/variantes_antigos.png")
	for r in rugs:
		r.queue_free()
	# sheet 2: the wavy runners, square ends (reto) and round ends (redondo), and a long serpente
	var sheet2 := [
		[&"ondinha", &"serpentina", 4.4, 0, "reto"], [&"losangos", &"zigue_zague", 4.4, 1, "reto"],
		[&"listras", &"serpentina", 4.4, 3, "redondo"], [&"aneis", &"zigue_zague", 4.4, 7, "redondo"],
		[&"ondinha", &"serpente", 10.0, 6, "reto"],
	]
	rugs = _place(w, sheet2, func(i: int) -> Vector3: return Vector3(-2.6 + (i % 2) * 5.2, 0, -2.2 + (i / 2) * 2.2) if i < 4 else Vector3(0, 0, 2.3))
	await process_frame
	for r in rugs:
		r.fill_state(Color(0, -1, -1, -1))
	for k in 30:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/tapetes_ondulados.png")
	# sheet 3: the rug composer, simple -> elaborate, plus a runner, a round, an oval and the old house looks
	for r in rugs:
		r.queue_free()
	var sheet3 := [
		[&"liso_creme", &"retangular", 1.7], [&"liso_terracota", &"retangular", 1.7], [&"listrado_verde", &"retangular", 1.7], [&"listrado_mostarda", &"quadrado", 1.3], [&"xadrez_azul", &"retangular", 1.7],
		[&"xadrez_rosa", &"quadrado", 1.3], [&"bolinhas", &"retangular", 1.7], [&"grade", &"retangular", 1.7], [&"xadrez_escoces", &"retangular", 1.7], [{"field": {"mat": &"Carpet007", "a": Color("d8705f"), "b": Color("f6ecdd")}, "frame": {"mat": &"Carpet013", "color": Color("d8705f"), "width": 0.07}}, &"retangular", 1.7],
		[&"moldura_azul", &"retangular", 1.7], [&"moldura_filete", &"retangular", 1.7], [{"field": {"mat": &"Fabric061", "a": Color("b9a27c"), "b": Color("efe3c8")}, "frame": {"mat": &"Carpet012", "color": Color("2f4f6e"), "width": 0.09}, "filetes": [{"color": Color("efe3c8"), "width": 0.01, "inset": 0.025}, {"color": Color("2f4f6e"), "width": 0.006, "inset": 0.055}]}, &"retangular", 1.7], [&"classico_verde", &"retangular", 1.7], [&"classico_azul", &"retangular", 1.7],
		[&"classico_azul", &"corredor", 2.2], [&"moldura_filete", &"redondo", 1.35], [&"classico_verde", &"oval", 1.7], [&"menu_azul", &"redondo", 1.35], [&"corredor_salvia", &"corredor", 2.2],
	]
	rugs = []
	for i in sheet3.size():
		var e: Array = sheet3[i]
		var spec := {"id": StringName("c_%d" % i), "shape": e[1], "size": e[2], "kind": &"liso"}
		if e[0] is Dictionary:
			spec.merge(e[0])
		else:
			spec["preset"] = e[0]
		var r := Rug.make(spec)
		r.position = Vector3(-4.8 + (i % 5) * 2.4, 0, -3.0 + (i / 5) * 2.0)
		w.add_child(r)
		rugs.append(r)
	await process_frame
	for r in rugs:
		r.fill_state(Color(0, -1, -1, -1))
	cam.size = 9.2
	cam.position = Vector3(0, 8, 2.2)
	for k in 30:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/tapetes_v3.png")
	print("shot")
	quit()


func _place(w: Node3D, rows: Array, at: Callable) -> Array[Rug]:
	var out: Array[Rug] = []
	for i in rows.size():
		var e: Array = rows[i]
		var spec := {"id": StringName("v_%d_%s" % [i, e[0]]), "kind": e[0], "shape": e[1], "size": e[2], "palette": e[3], "bends": 3}
		if e.size() > 4:
			spec["end"] = e[4]
		if e[1] == &"serpente":
			spec["width"] = 0.55
			spec["bends"] = 4
		var r := Rug.make(spec)
		r.position = at.call(i)
		w.add_child(r)
		out.append(r)
	return out
