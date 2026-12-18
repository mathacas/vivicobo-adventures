extends SceneTree
## Prints of the contract screens at the current --resolution: contratos (tag focused), finalizar (dirty), resultado (partial).
func _initialize() -> void:
	await process_frame
	var E: Node = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__render_contrato.cfg"
	E.reset()
	var c: Contratos = load("res://scenes/ui/contratos.tscn").instantiate()
	for i in 6:
		c.contracts.append(ContractCatalog.generate(60 + i, {"size": ["P", "M", "G", "M", "G", "P"][i], "owned_tools": [&"aspirador", &"agua"]}))
	root.add_child(c)
	c.sel = 2
	c.focus = Contratos.Focus.TAGS
	c._render()
	for i in 30:
		await process_frame
	c.sel = 2
	c.focus = Contratos.Focus.TAGS
	c._render()
	for i in 40:
		await process_frame
	var w := root.get_texture().get_image().get_width()
	_shot("contratos_%d" % w)
	c.queue_free()
	var k: Dictionary = c.contracts[2]
	var f := FinishConfirm.new()
	f.contract = k
	f.clean = 0.2
	f.missing_rooms = ["Sala", "Quarto", "Cozinha"]
	root.add_child(f)
	for i in 40:
		await process_frame
	_shot("finalizar_%d" % w)
	f.queue_free()
	var r: Resultado = load("res://scenes/ui/resultado.tscn").instantiate()
	r.contract = k
	r.run = {"clean": 0.2, "extras_done": [], "time_left": -1.0, "penalties": 0}
	r.rooms = [{"name": "Sala", "done": true}, {"name": "Quarto", "done": false}, {"name": "Cozinha", "done": false}, {"name": "Banheiro", "done": false}]
	root.add_child(r)
	for i in 300:
		await process_frame
	_shot("resultado_%d" % w)
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__render_contrato.cfg"))
	quit()


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("res://planos/prints/telas/%s.png" % n)
