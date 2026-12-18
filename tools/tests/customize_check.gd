extends SceneTree
## Robot customization screen: opens only at the base, pauses the tree, back changes nothing and saves
## nothing, confirm dresses the real robot and saves. Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RobotLook.PATH))
	await process_frame
	var eco: Node = root.get_node("/root/Economy")
	var keep_path: String = eco.path
	eco.path = "user://__cz_check.cfg"
	eco.reset()
	for it in BoxTable.items():
		eco.grant(StringName(it.key))  # the flow tests below dress freely: every box item is won
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 30:
		await process_frame
	var robot: Robot = room.robot
	robot.forced_input = Vector2.ZERO
	var cz: RobotCustomizer = room.hud.find_children("*", "RobotCustomizer", true, false)[0]
	_check(not cz.can_open() or robot.at_base(), "só abre na base")
	robot.global_position = Vector3(1.0, 0.0, 1.0)
	await physics_frame
	_check(not cz.can_open(), "longe da base não abre")
	for st in get_nodes_in_group(&"water_station"):
		robot.global_position = (st as Node3D).global_position + Vector3(-0.3, 0, 0)
	robot.velocity = Vector3.ZERO
	for i in 5:
		await process_frame
	_check(cz.can_open(), "na base abre")
	var c0: Color = robot.model().body["color"]
	cz.open()
	for i in 5:
		await process_frame
	_check(paused, "abrir pausa o jogo")
	for i in 60:  # the open animation (slide-in) has to be over
		await process_frame
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:  # the card: same size AND on-screen position on every tab and item
		root.size = sz
		await _settle()
		var rects := {}
		var inside := true
		for ti in cz._cats.size():
			cz._cat = ti
			for it in cz._options(cz._cats[ti]).size():
				cz._sel[cz._cats[ti]] = it
				cz._rebuild()
				await _settle()
				var r: Rect2 = cz._card.get_global_rect()
				rects[str(r)] = true
				inside = inside and root.get_visible_rect().encloses(r)
		_check(rects.size() == 1, "menu: mesmo tamanho e posição em todas as abas/itens a %s: %s" % [sz, rects.keys()])
		_check(inside, "menu inteiro dentro da janela a %s" % sz)
		cz._cat = 0
		for c in cz._cats:
			cz._sel[c] = cz._worn_index(c)
		cz._rebuild()
	_check(&"traseira" in cz._cats and &"asas" in cz._cats, "abas Traseira e Asas existem (%s)" % str(cz._cats))
	_check(&"baloes" in cz._options(&"chapeu") and &"bandeira_brasil" in cz._options(&"antena"), "balões no Chapéu e bandeiras na Antena")
	var nsp := 0
	for c in [&"acabamento", &"estampa"]:
		for id in cz._options(c):
			if cz._is_special(c, id):
				nsp += 1
	_check(nsp >= 15, "✦ em acabamentos e estampas especiais (%d)" % nsp)
	var hs := {}
	for i in cz._cats.size():  # the card keeps its height on every tab
		for j in 3:
			await process_frame
		hs[snappedf(cz._card.size.y, 0.5)] = true
		cz._tab(1)
	_check(hs.size() == 1, "altura do menu fixa em todas as abas " + str(hs.keys()))
	cz._step(Vector2i(0, 1))
	_check((robot.model().body["color"] as Color).is_equal_approx(c0), "o robô de verdade não muda durante a prévia")
	cz.close()
	for i in 60:
		await process_frame
	_check(not paused, "voltar despausa")
	_check((robot.model().body["color"] as Color).is_equal_approx(c0), "voltar não muda a cor")
	_check(not FileAccess.file_exists(RobotLook.PATH), "voltar não salva")
	cz.open()
	for i in 5:
		await process_frame
	cz._accept()  # Cor tab: accept opens the grid of Cor 1
	_check(cz._gmode == 0, "✕ na aba Cor abre a grade da Cor 1")
	cz._step(Vector2i(1, 0))
	cz._accept()  # confirm: the hovered colour is worn, screen stays open
	_check(cz._open and not (robot.model().body["color"] as Color).is_equal_approx(c0), "equipar veste a skin e não fecha a tela")
	var bad := PackedStringArray()
	for k in cz._options(&"cor").size():  # hover each skin: the preview model repaints; equip: the real one does
		var id: StringName = cz._options(&"cor")[cz._sel[&"cor"]]
		var want: Color = cz._color_of(id)
		if not (cz._model.body["color"] as Color).is_equal_approx(want):
			bad.append("prévia " + str(id))
		cz._accept()
		if not (robot.model().body["color"] as Color).is_equal_approx(want):
			bad.append("robô " + str(id))
		cz._step(Vector2i(1, 0) if k < 4 else Vector2i(0, 1))
	_check(bad.is_empty(), "skins atualizam o modelo ao vivo: " + ", ".join(bad))
	cz._grid_close()
	cz._step(Vector2i(0, 1))  # row Cor 2
	cz._accept()
	_check(cz._gmode == 1, "Cor 2 abre a própria grade")
	await process_frame
	_check(cz._list.get_combined_minimum_size().y <= cz._list.custom_minimum_size.y + 0.5, "grade de cores cabe na área fixa da lista (%.0f vs %.0f)" % [cz._list.get_combined_minimum_size().y, cz._list.custom_minimum_size.y])
	cz._step(Vector2i(1, 0))
	cz._accept()
	_check(robot.model().body.get("color2") is Color and cz._model.body.get("color2") is Color, "Cor 2 escolhida vai ao robô e à prévia")
	cz._step(Vector2i(-1, 0))
	cz._accept()
	_check(robot.model().body.get("color2") == null, "'Igual à Cor 1' volta a Cor 2 para null")
	cz._grid_close()
	for i in 3:
		cz._step(Vector2i(1, 0))  # tabs: acabamento, estampa, antena
	cz._step(Vector2i(0, 1))  # hover: Posição -> Nenhum? the first step lands on the first accessory
	cz._step(Vector2i(0, 1))
	_check(robot.model().accessory.get(&"antena") == null, "só passar por cima não veste (prévia)")
	cz.equip()
	_check(robot.model().accessory.get(&"antena") != null, "equipar veste a antena")
	cz.equip()  # accept again on the worn one takes it off
	_check(robot.model().accessory.get(&"antena") == null, "equipar o que já veste tira")
	_check(cz._picked(&"antena") != null and cz._worn_index(&"antena") == 0, "tirar mantém o cursor no item e o ✓ vai para Nenhum")
	cz.equip()
	for i in 3:  # centro -> esquerda -> direita -> duas
		cz._cycle_antenna()
	_check(cz._worn_mount() == &"duas" and robot.model().worn_mounts(&"antena").size() == 2, "□ cicla até Duas (2 antenas)")
	cz._cycle_antenna()
	_check(cz._worn_mount() == &"center" and robot.model().worn_mounts(&"antena").size() == 1, "□ volta ao Centro (1 antena)")
	cz._enter_edit()  # fine-tune: nudge, clamp, reset
	await process_frame
	_check(cz._list.get_combined_minimum_size().y <= cz._list.custom_minimum_size.y + 0.5, "ajuste: título + 8 linhas cabem na área fixa da lista (%.0f vs %.0f)" % [cz._list.get_combined_minimum_size().y, cz._list.custom_minimum_size.y])
	for i in 100:
		cz._edit_step(Vector2i(1, 0))
	var tx: Dictionary = RobotLook.get_xf(cz._picked(&"antena"))
	_check(Vector2(tx["x"], tx["y"]).length() <= RobotLook.OFFSET_MAX + 0.0001 and tx["x"] > 0.0, "ajuste fino: deslocamento limitado ao topo")
	cz._xf_set({"x": 0.0, "y": 0.0, "yaw": 0.0, "scale": 9.0})
	_check(is_equal_approx(RobotLook.get_xf(cz._picked(&"antena"))["scale"], RobotLook.SCALE_MAX), "ajuste fino: escala limitada a 2x")
	cz._xf_set({"x": 0.0, "y": 0.0, "yaw": 0.0, "scale": 1.0})
	cz._edit_step(Vector2i(0, 1))
	cz._edit_step(Vector2i(0, 1))
	cz._edit_step(Vector2i(0, 1))
	cz._edit_step(Vector2i(0, 1))
	cz._edit_step(Vector2i(0, 1))  # row: Largura
	for i in 100:
		cz._edit_step(Vector2i(1, 0))
	_check(is_equal_approx(RobotLook.get_xf(cz._picked(&"antena"))["sw"], RobotLook.STRETCH_MAX) and cz._erow == 5, "ajuste fino: linha Largura sobe e para no máximo")
	cz._xf_set({})
	_check(not RobotLook.xf.has(cz._picked(&"antena")), "ajuste fino: zerar limpa também largura/altura")
	_check(not RobotLook.xf.has(cz._picked(&"antena")), "ajuste fino: zerar limpa")
	cz._exit_edit()
	cz._step(Vector2i(0, 1))  # hover another antenna (not worn): Ajustar wears it first
	var other: Variant = cz._picked(&"antena")
	cz._enter_edit()
	_check(robot.model().accessory.get(&"antena") == other and cz._edit, "Ajustar num item não vestido veste primeiro")
	cz._exit_edit()
	RobotLook.set_xf(&"bola", {"x": 0.02, "y": 0.0, "yaw": 10.0, "scale": 1.2})
	cz.reset_look()
	var rm := robot.model()
	var none := true
	for sl in RobotModel.ACCESSORIES:
		none = none and rm.accessory.get(sl) == null
	_check(none and RobotLook.xf.is_empty() and (rm.body["color"] as Color).is_equal_approx(RobotCustomizer.DEFAULT_BODY["color"]) and cz._model.accessory.get(&"antena") == null, "limpar visual: sem acessórios, cor padrão, ajustes zerados (robô e prévia)")
	cz._step(Vector2i(1, 0))  # leave the tab: hover goes back to what is worn
	cz._step(Vector2i(1, 0))
	cz.close()
	for i in 60:
		await process_frame
	_check(not paused, "sair despausa")
	# box items stay locked until a box gives them (Economy keys: slot:id, fin:id, pat:id)
	eco.reset()
	var bola := &"bola3"
	_check(not cz.is_unlocked(&"antena", bola) and not cz.is_unlocked(&"acabamento", &"metal") and cz.is_unlocked(&"antena", null), "item de caixa começa trancado, 'Nenhum' é livre")
	var won: Dictionary = BoxTable.roll(&"caixinha", func(k: String) -> bool: return eco.owns(StringName(k)))
	for it in won.items:
		eco.grant(StringName(it.key))
	var all_open := not (won.items as Array).is_empty()
	for it in won.items:
		var cat: StringName = &"acabamento" if it.kind == "fin" else (&"estampa" if it.kind == "pat" else it.slot)
		all_open = all_open and cz.is_unlocked(cat, it.id)
	_check(all_open, "o que a caixa deu aparece destrancado no customizador")
	var saved: Color = robot.model().body["color"]
	robot.model().set_body(Color.BLACK, &"fosco", &"lisa")
	RobotLook.apply(robot)
	_check((robot.model().body["color"] as Color).to_html(false) == saved.to_html(false), "o visual salvo volta ao carregar")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RobotLook.PATH))
	eco.reset()
	eco.path = keep_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__cz_check.cfg"))
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _settle() -> void:
	for i in 4:
		await process_frame
