extends SceneTree
## The house size tiers side by side at the same scale (human: approve micro / P / M / G by eye): one generated
## house per tier, the iso camera at one fixed orthographic size, then the four shots in a row with labels.
## bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 1600x1200 -s res://tools/gen/render_tamanhos.gd -- [dir=<abs>] [seed=9]

const ORTHO := 25.0  ## metres over the window height (each tile is its centre 3/4): an enorme fits
const TIERS := [["PP", "Mínima (kitnet)"], ["P", "Pequena"], ["M", "Média"], ["G", "Grande"], ["GG", "Enorme"]]


func _initialize() -> void:
	var dir := "res://planos/prints"
	var base := 9
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
		elif a.begins_with("seed="):
			base = int(a.substr(5))
	var shots: Array[Image] = []
	var labels: Array[String] = []
	for t: Array in TIERS:
		var c := _contract(String(t[0]), base)
		CasaGeradaLevel.pending_contract = c
		var lvl: CasaGeradaLevel = load("res://scenes/levels/casa_gerada.tscn").instantiate()
		root.add_child(lvl)
		for i in 20:
			await process_frame
		lvl.hud.visible = false
		for n: Node in lvl.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
		for n: Node in lvl.get_tree().get_nodes_in_group(&"blockout_label"):
			(n as Node3D).visible = false
		lvl.camera.set_process(false)
		lvl.camera.set_physics_process(false)
		var d: Dictionary = lvl.data
		var centre := Vector3(0, 0, float(d.yard_d) * 0.5)
		var cam := Camera3D.new()
		lvl.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = ORTHO
		cam.look_at_from_position(centre + Vector3(0.62, 0.75, 0.62).normalized() * 40.0, centre, Vector3.UP)
		cam.current = true
		for i in 30:
			await process_frame
		var full := root.get_texture().get_image()
		var fs := full.get_size()
		shots.append(full.get_region(Rect2i(fs.x / 8, fs.y / 8, fs.x * 3 / 4, fs.y * 3 / 4)))  # the centre: same scale for all
		labels.append("%s — %.1f × %.1f m (%d m²)" % [t[1], d.house_w, d.house_d, int(round(float(d.house_w) * float(d.house_d)))])
		print("shot %s %s %s" % [t[0], d.get("tier", "?"), labels.back()])
		lvl.queue_free()
		await process_frame
	# a 2 x 2 grid: four shots, a label over each (no HUD badges)
	for n: Node in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var size := shots[0].get_size()
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui)
	var bg := ColorRect.new()
	bg.color = Color(0.67, 0.53, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bg)
	var row := GridContainer.new()
	row.columns = 3
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override(&"h_separation", 0)
	row.add_theme_constant_override(&"v_separation", 0)
	ui.add_child(row)
	for i in shots.size():
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var lb := Label.new()
		lb.text = labels[i]
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_font_size_override(&"font_size", 30)
		lb.add_theme_color_override(&"font_color", Color.WHITE)
		lb.add_theme_color_override(&"font_outline_color", Color(0.2, 0.12, 0.3))
		lb.add_theme_constant_override(&"outline_size", 6)
		col.add_child(lb)
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(shots[i])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(tr)
	for i in 10:
		await process_frame
	var out := root.get_texture().get_image()
	out.save_png(dir + "/casa_gerada_tamanhos.png")
	print("saved %s/casa_gerada_tamanhos.png (%s)" % [dir, size])
	quit()


## A contract that builds the tier: the kitnet for one person, the others an ordinary family job.
func _contract(size: String, base: int) -> Dictionary:
	for k in 200:
		var c := ContractCatalog.generate(base + k * 17, {"size": {"PP": "P", "GG": "G"}.get(size, size), "type": &"padrao"})
		if String(c.size) != {"PP": "P", "GG": "G"}.get(size, size):
			continue
		if size == "GG":
			c.size = "GG"
		if size == "PP":
			c.size = "PP"
			c.household = &"solteiro"
			c.rooms.kids = []
			c.rooms.bedrooms = 1
		var want: String = {"PP": "micro", "P": "pequena", "M": "media", "G": "grande", "GG": "enorme"}[size]
		if HouseGen.build(c).get("tier", "") == want:
			return c
	return ContractCatalog.generate(base, {"size": "P"})
