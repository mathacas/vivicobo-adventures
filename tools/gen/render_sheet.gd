extends SceneTree
## Contact sheet of every menu / HUD screen at the current --resolution: `-- phase=antes|depois`.
## Writes planos/prints/telas/folha/<phase>_<name>_<w>.png per screen and folha_<phase>_<w>.png (a 3-column grid, half size).
var phase := "depois"
var names: Array[String] = []
var shots: Array[Image] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("phase="):
			phase = a.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://planos/prints/telas/folha"))
	await process_frame
	var E: Node = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__sheet.cfg"
	E.reset()
	E.earn("sheet", &"seed", 640, &"test")
	var k := ContractCatalog.generate(60, {"size": "G", "owned_tools": [&"aspirador", &"agua"]})
	E.active_contract = k
	# main menu + slots
	var m: MainMenu = load("res://scenes/main_menu.tscn").instantiate()
	m.change_scene = false
	root.add_child(m)
	await _frames(80)
	_shot("menu")
	m._show_panel(MainMenu.Screen.SLOTS)
	await _frames(30)
	_shot("slots")
	m._show_panel(MainMenu.Screen.OPTIONS)
	await _frames(30)
	_shot("opcoes")
	m.queue_free()
	await _frames(2)
	await _screen("base", load("res://scenes/ui/hub_menu.tscn").instantiate(), 50)
	var c: Contratos = load("res://scenes/ui/contratos.tscn").instantiate()
	for i in 6:
		c.contracts.append(ContractCatalog.generate(60 + i, {"size": ["P", "M", "G", "M", "G", "P"][i], "owned_tools": [&"aspirador", &"agua"]}))
	root.add_child(c)
	await _frames(30)
	c.sel = 2
	c.focus = Contratos.Focus.TAGS
	c._render()
	await _frames(40)
	_shot("contratos")
	c.queue_free()
	await _frames(2)
	var l: Loja = load("res://scenes/ui/loja.tscn").instantiate()
	root.add_child(l)
	await _frames(50)
	_shot("loja_oficina")
	l.switch(1)
	await _frames(50)
	_shot("loja_caixas")
	l.queue_free()
	await _frames(2)
	var f := FinishConfirm.new()
	f.contract = k
	f.clean = 0.2
	f.missing_rooms = ["Sala", "Quarto"]
	await _screen("finalizar", f, 40)
	var r: Resultado = load("res://scenes/ui/resultado.tscn").instantiate()
	r.contract = k
	r.run = {"clean": 0.55, "extras_done": [], "time_left": -1.0, "penalties": 0, "measure": {"rooms": [
		{"name": "Cozinha", "task": &"comodo_cozinha", "f": 1.0, "kinds": {}}, {"name": "Sala", "task": &"comodo_sala", "f": 0.6, "kinds": {&"poeira": 1.0, &"mancha": 0.2}},
		{"name": "Banheiro", "task": &"comodo_banheiro", "f": 0.0, "kinds": {&"mancha": 0.0}}], "heavy": {}}}
	r.rooms = [{"name": "Sala", "done": true}, {"name": "Quarto", "done": false}]
	await _screen("resultado", r, 700)
	# the house HUD + pause
	var room: Node = load("res://scenes/levels/fase1.tscn").instantiate()
	root.add_child(room)
	current_scene = room
	await _frames(120)
	_shot("hud")
	var pm := room.find_children("*", "PauseMenu", true, false).filter(func(m: Node) -> bool: return m.get_script() == PauseMenu)  # not the Dock / Terminal subclasses
	if not pm.is_empty():
		pm[0].open()
		await _frames(40)
		_shot("pausa")
		pm[0].close()
	room.queue_free()
	await _frames(2)
	_sheet()
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__sheet.cfg"))
	quit()


func _screen(n: String, node: Node, frames: int) -> void:
	root.add_child(node)
	await _frames(frames)
	_shot(n)
	node.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	var img := root.get_texture().get_image()
	names.append(n)
	shots.append(img)
	img.save_png("res://planos/prints/telas/folha/%s_%s_%d.png" % [phase, n, img.get_width()])


func _sheet() -> void:
	if shots.is_empty():
		return
	var w := shots[0].get_width() / 2
	var h := shots[0].get_height() / 2
	var cols := 3
	var rows := ceili(shots.size() / float(cols))
	var out := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
	out.fill(Color(0.1, 0.1, 0.12))
	for i in shots.size():
		var im := shots[i].duplicate() as Image
		im.convert(Image.FORMAT_RGB8)
		im.resize(w, h, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	out.save_png("res://planos/prints/telas/folha_%s_%d.png" % [phase, shots[0].get_width()])
