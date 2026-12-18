extends SceneTree
## One print per menu screen in planos/prints/telas/: menu, slots, base, contratos, loja_oficina, loja_caixas, resultado.
func _initialize() -> void:
	await process_frame
	var E: Node = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__telas.cfg"
	E.reset()
	E.earn("telas", &"seed", 640, &"test")
	var m: MainMenu = load("res://scenes/main_menu.tscn").instantiate()
	m.change_scene = false
	root.add_child(m)
	await _frames(80)
	_shot("menu")
	m._pick_slots(true)
	await _frames(30)
	_shot("slots")
	m.queue_free()
	var h: HubMenu = load("res://scenes/ui/hub_menu.tscn").instantiate()
	h.change_scene = false
	root.add_child(h)
	await _frames(60)
	_shot("base")
	h.queue_free()
	var c: Contratos = load("res://scenes/ui/contratos.tscn").instantiate()
	for i in 6:
		c.contracts.append(ContractCatalog.generate(40 + i, {"size": ["P", "P", "M", "M", "G", "G"][i], "owned_tools": [&"aspirador", &"agua", &"desengordurante"]}))
	root.add_child(c)
	c.sel = 2
	c._render()
	await _frames(60)
	_shot("contratos")
	c.queue_free()
	var l: Loja = load("res://scenes/ui/loja.tscn").instantiate()
	root.add_child(l)
	await _frames(60)
	_shot("loja_oficina")
	l.switch(1)
	await _frames(60)
	_shot("loja_caixas")
	l.queue_free()
	var r: Resultado = load("res://scenes/ui/resultado.tscn").instantiate()
	r.contract = ContractCatalog.generate(5, {"size": "M"})
	r.run = {"clean": 1.0, "extras_done": [], "time_left": -1.0, "penalties": 0}
	root.add_child(r)
	await _frames(240)
	_shot("resultado")
	r.queue_free()
	await _frames(2)
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__telas.cfg"))
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("res://planos/prints/telas/%s.png" % n)
