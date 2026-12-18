extends SceneTree
## Contract extras (planos/decisoes.md "Contratos novos" D and E): the client book brings clients back,
## lost and found (carry, drop on the pad, take back) and its payout rows, and the vase debt (only broken
## vases go below 0; a share of later pay goes to it, one "Dívida com" line).

var _fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	var E: Node = root.get_node(^"/root/Economy")
	E.path = "user://test_contract_extras.cfg"
	E.reset()
	# --- 1) client book -> returning clients
	var c := ContractCatalog.generate(321, {"size": "P"})
	_check(E.returning_offer(77, []).is_empty(), "livro vazio: nenhum cliente de volta")
	E.active_contract = c
	ContractFlow.settle({"total": 50}, "test:book")
	_check(E.clients.has(str(c.client)) and int(E.clients[str(c.client)].visits) == 1, "a entrega guarda o cliente no livro (%s)" % str(E.clients.keys()))
	var back := {}
	for s in 20:
		back = E.returning_offer(1000 + s, [])
		if not back.is_empty():
			break
	_check(not back.is_empty() and back.client == c.client and int(back.visits) == 1 and back.type == &"retorno" or (not back.is_empty() and back.client == c.client and int(back.visits) == 1),
		"o quadro traz o cliente de volta (%s, visita %s, %s)" % [back.get("client", "-"), back.get("visits", "-"), back.get("type", "-")])
	E.save_progress()
	E.clients = {}
	E.load_progress()
	_check(E.clients.has(str(c.client)), "o livro de clientes sobrevive ao salvar e carregar")
	# --- 2) vase debt
	var vases := [{"label": "Vaso fino quebrado", "amount": 400}]
	var pv := ContractCatalog.payout(c, 1.0, [], -1.0, 0, vases)
	_check(int(pv.total) == 0 and int(pv.debt) > 0, "vasos demais: total 0 e dívida %d" % int(pv.debt))
	var p_pen := ContractCatalog.payout(c, 0.0, [], -1.0, 3)
	_check(int(p_pen.total) == 0 and int(p_pen.debt) == 0, "ônus comum nunca gera dívida")
	E.active_contract = c
	ContractFlow.settle(pv, "test:vase")
	var owed: int = E.debt_total()
	_check(owed == int(pv.debt) and int(E.debts.get(str(c.client), 0)) == owed, "a dívida fica com o cliente (%d)" % owed)
	var cut: Array = E.debt_cut(200)
	_check(cut.size() == 1 and int(cut[0].amount) == mini(30, owed), "15%% do pagamento seguinte vai para a dívida (%s)" % str(cut))
	E.active_contract = ContractCatalog.generate(654, {"size": "P"})
	ContractFlow.settle({"total": 170, "debt_cut": cut}, "test:after")
	_check(E.debt_total() == owed - int(cut[0].amount), "a dívida diminui (%d -> %d)" % [owed, E.debt_total()])
	ContractFlow.settle({"total": 170, "debt_cut": cut}, "test:after")
	_check(E.debt_total() == owed - int(cut[0].amount), "repetir a mesma entrega não paga a dívida de novo")
	# --- 3) lost and found rows
	var lc := ContractCatalog.generate(5, {"size": "P"})
	lc.lost = {"wanted": [{"id": &"anel_certo", "desc": "o anel"}, {"id": &"chave_certo", "desc": "a chave"}],
		"decoys": [{"id": &"anel_falso_1", "desc": "o anel de joia azul"}]}
	var all := ContractCatalog.payout(lc, 1.0, [], -1.0, 0, [], [&"anel_certo", &"chave_certo"])
	var part := ContractCatalog.payout(lc, 1.0, [], -1.0, 0, [], [&"anel_certo"])
	var wrong := ContractCatalog.payout(lc, 1.0, [], -1.0, 0, [], [&"anel_falso_1"])
	var none := ContractCatalog.payout(lc, 1.0, [], -1.0, 0, [], [])
	_check(int(all.total) > int(part.total) and int(part.total) > int(none.total) and int(wrong.total) < int(none.total),
		"achados: tudo > parcial > nada > item errado (%d, %d, %d, %d)" % [all.total, part.total, none.total, wrong.total])
	# --- 5) soap loadout (the allergic client)
	_check(E.owned_soaps() == [&"comum"] and E.equipped_soap() == &"comum", "sabão comum já vem e está equipado")
	_check(not E.equip(&"antialergico"), "sem comprar, não equipa o antialérgico")
	E.coins += 1000
	_check(E.buy(&"sabao_antialergico") and &"antialergico" in E.owned_soaps(), "a Loja vende o sabão antialérgico")
	_check(E.price_of(&"sabao_antialergico") == -1, "comprado uma vez, sai da Loja")
	_check(E.equip(&"antialergico") and E.equipped_soap() == &"antialergico", "equipar o antialérgico")
	var rbt := Node3D.new()
	var rs := GDScript.new()
	rs.source_code = "extends Node3D\nvar items := {}\nvar tank_cap := {}\nvar soap_kind := &\"comum\"\n"
	rs.reload()
	rbt.set_script(rs)
	E.apply_to(rbt)
	_check(rbt.get(&"soap_kind") == &"antialergico", "o robô leva o sabão equipado")
	rbt.free()
	E.save_progress()
	E.soap = &"comum"
	E.load_progress()
	_check(E.equipped_soap() == &"antialergico", "o sabão equipado sobrevive ao salvar e carregar")
	var alerg := {}
	for s in 300:
		var g := ContractCatalog.generate(s, {"size": "P"})
		if &"alergico" in g.modifiers:
			alerg = g
			break
	_check(not alerg.is_empty() and E.contract_requires(alerg) == {"soap": &"antialergico"} and E.contract_requires(c).is_empty(),
		"o cliente alérgico pede o antialérgico; os outros não pedem nada")
	if not alerg.is_empty():
		var ok_p := ContractCatalog.payout(alerg, 1.0, [], -1.0, 0)
		var bad_p := ContractCatalog.payout(alerg, 1.0, [], -1.0, 0, [], [], [{"label": "Sabão comum (cliente alérgico)", "amount": int(round(alerg.base_pay * ContractCatalog.SOAP_WRONG))}])
		_check(int(bad_p.total) < int(ok_p.total) and int(bad_p.stars) < int(ok_p.stars) and (bad_p.rows as Array).any(func(r: Dictionary) -> bool: return r.kind == "loss" and str(r.label).begins_with("Sabão comum")),
			"sabão comum no alérgico: linha de perda e menos estrelas (%d < %d)" % [bad_p.total, ok_p.total])
	# --- 4) carry and drop
	var level := Node3D.new()
	root.add_child(level)
	var fake := GDScript.new()
	fake.source_code = "extends Node3D\nvar suctioning := true\n"
	fake.reload()
	var robot := Node3D.new()
	robot.set_script(fake)
	robot.add_to_group(&"robot")
	level.add_child(robot)
	var station := Node3D.new()
	level.add_child(station)
	station.position = Vector3(2, 0, 0)
	var drop := LostDrop.new()
	drop.slots = 2
	station.add_child(drop)
	var item := Node3D.new()
	item.add_to_group(LostCarry.ITEM_GROUP)
	item.set_meta(&"lost_id", &"anel_certo")
	level.add_child(item)
	item.position = Vector3(0.1, 0, 0)
	var carry := LostCarry.attach(level)
	await _frames(4)
	_check(carry.carried().size() == 1, "aspirar o item faz ele grudar no robô")
	robot.position = Vector3(1.5, 0, 0)
	await _frames(20)
	_check(carry.carried().size() == 1 and drop.items().is_empty(), "fora da zona continua carregando")
	robot.position = station.position
	await _frames(4)
	_check(drop.items() == [&"anel_certo"] and carry.carried().is_empty(), "o centro do robô na zona solta o item (%s)" % str(drop.items()))
	await _frames(30)  # the item settles into its slot, next to the robot centre
	_check(carry.carried().size() == 1 and drop.items().is_empty(), "aspirar na zona tira o item de lá")
	await _frames(10)
	_check(carry.carried().size() == 1, "não solta de novo antes de sair da zona")
	robot.position = Vector3(0, 0, 0)
	await _frames(4)
	robot.position = station.position
	await _frames(4)
	_check(drop.items() == [&"anel_certo"], "saiu e voltou: solta de novo")
	level.queue_free()
	E.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(E.path))
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falha(s)" % _fails.size()))
	for f in _fails:
		print("FALHA ", f)
	quit(0 if _fails.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
