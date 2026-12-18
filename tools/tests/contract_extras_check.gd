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
	# --- 5) Plus tools: Sabão Plus is the antiallergic soap (used by itself once owned), the rest are flags
	var alerg := {}
	for s in 300:
		var g := ContractCatalog.generate(s, {"size": "P"})
		if &"alergico" in g.modifiers:
			alerg = g
			break
	_check(not E.SHOP.has(&"sabao_antialergico"), "não existe mais um sabão antialérgico separado")
	var req: Dictionary = E.contract_requires(alerg)
	_check(not alerg.is_empty() and req.get("upgrade") == &"sabao_plus" and req.get("label") == "Precisa do Sabão Plus" and not req.owned and E.contract_requires(c).is_empty(),
		"o alérgico precisa do Sabão Plus (%s)" % str(req))
	_check(E.best_soap() == &"comum", "sem o Plus, o robô usa o sabão comum")
	E.coins += 5000
	E.buy(&"tool_thinner")  # the Thinner Plus needs the Thinner
	for id: StringName in [&"sabao_plus", &"cera_plus", &"cortador_plus", &"thinner_plus", &"secador_turbo"]:
		_check(E.buy(id) and E.price_of(id) == -1, "%s: compra única e permanente" % id)
	_check(E.best_soap() == &"plus" and bool(E.contract_requires(alerg).owned), "com o Plus, o robô usa ele sozinho (antialérgico)")
	var rbt := Node3D.new()
	var rs := GDScript.new()
	rs.source_code = "extends Node3D\nvar items := {}\nvar tank_cap := {}\nvar soap_kind := &\"comum\"\n"
	rs.reload()
	rbt.set_script(rs)
	E.apply_to(rbt)
	var it: Dictionary = rbt.get(&"items")
	_check(rbt.get(&"soap_kind") == &"plus" and it.get(&"sabao_plus") and it.get(&"cera_plus") and it.get(&"lamina_plus"),
		"o robô recebe o Sabão Plus e as flags Plus")
	rbt.free()
	# second axis: levels (2 each), bought one at a time, then gone from the shop
	for id: StringName in [&"alcance_agua", &"alcance_cortador", &"politriz", &"alcance_secador"]:
		_check(E.buy(id) and E.buy(id) and E.price_of(id) == -1 and E.level_of(id) == 2, "%s: 2 níveis" % id)
	var R := Robot.new()
	R.skirt = RobotPolishSkirt.new()
	var base := {}
	for p: StringName in [&"desengordurante", &"cera", &"thinner"]:
		R.product = p
		base[p] = [R.tank_use(), R.mop_power_k()]
	var vac0 := R.vacuum_reach()
	var reach0 := R.mow_reach()
	var blow0 := R.blow_reach()
	var cut0 := R.mow_power()
	var pol0 := R.polish_reach()
	_check(vac0 > Robot.RADIUS * 1.04 and vac0 < Robot.RADIUS * 1.1, "o aspirador começa só um pouco além do corpo (%.3f m)" % vac0)
	for k: StringName in [&"sabao_plus", &"cera_plus", &"lamina_plus", &"thinner_plus", &"secador_turbo"]:
		R.items[k] = true
	_check(is_equal_approx(R.mow_reach(), reach0), "Cortador Plus não aumenta o alcance (é o outro eixo)")
	E.apply_to(R)
	R.product = &"desengordurante"
	_check(R.tank_use() < base[&"desengordurante"][0] * 0.7 and R.mop_power_k() > 2.0, "Sabão Plus gasta menos e tira mais forte")
	R.product = &"cera"
	_check(R.tank_use() < base[&"cera"][0] * 0.7, "Cera Plus gasta menos")
	R.product = &"thinner"
	_check(R.mop_power_k() > 2.0 and R.scrape_k() > 2.0, "Thinner Plus: tinta seca em 1 passada e espátula mais rápida")
	_check(R.dryer_k() > 1.5, "Secador Plus seca mais rápido")
	_check(is_equal_approx(R.vacuum_reach() / Robot.RADIUS, 1.15), "Bocal nível 2: 15%% além do corpo (%.2f)" % (R.vacuum_reach() / Robot.RADIUS))
	_check(R.mow_reach() > reach0 * 1.15 and R.blow_reach() > blow0 * 1.4 and R.mow_power() > cut0 * 1.5,
		"Cortador: lâmina e sopro mais longe (%.2f / %.2f), corte mais limpo" % [R.mow_reach() / reach0, R.blow_reach() / blow0])
	_check(pol0 <= 0.0 or is_equal_approx(R.polish_reach() / pol0, 1.2), "Politriz nível 2: +20%%")
	_check(int(R.levels.get(&"alcance_secador", 0)) == 2, "o robô recebe os níveis do Secador")
	R.skirt.free()
	R.free()
	# one pass of the Sabão over an oil stain: the regular soap leaves some, the Plus lifts it
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await physics_frame
	var oil: FloorPatch = null
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.stain_kind == &"oleo" and _find_stain(p) != Vector3.INF:
			oil = p
			break
	_check(oil != null, "a galeria tem uma mancha de óleo")
	if oil:
		var q := _find_stain(oil)
		var q2 := _find_stain(oil, q)  # a second stain, away from the first: the Plus gets a fresh one
		var g0 := oil.sample(q, 0.0).y
		var h0 := oil.sample(q2, 0.0).y if q2 != Vector3.INF else 0.0
		var dwell := 2.0 * Robot.RADIUS / 1.1  # one pass at full speed: how long a point stays under the mop
		var n := int(dwell * 60.0)
		for i in n:
			oil.clean(q, Robot.RADIUS, 0.0, true, 1.2 * (1.0 / 60.0), 1000.0, 0.0, &"desengordurante")
		var g1 := oil.sample(q, 1000.0).y
		for i in n:
			oil.clean(q2, Robot.RADIUS, 0.0, true, 1.2 * Robot.SABAO_PLUS_POWER * (1.0 / 60.0), 1000.0, 0.0, &"desengordurante")
		var g2 := oil.sample(q2, 1000.0).y
		_check(q2 != Vector3.INF and g1 > g0 * 0.15 and g2 < h0 * 0.05, "uma passada: sabão comum deixa óleo (%.2f -> %.2f), o Plus tira (%.2f -> %.2f)" % [g0, g1, h0, g2])
	room.queue_free()
	await process_frame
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


func _find_stain(patch: FloorPatch, away := Vector3.INF) -> Vector3:
	var best := Vector3.INF
	var top := 0.5
	for y in 40:
		for x in 40:
			var q := patch.global_position + Vector3((x / 39.0 - 0.5) * 1.6, 0, (y / 39.0 - 0.5) * 1.6)
			if away != Vector3.INF and q.distance_to(away) < 0.45:
				continue
			var g := patch.sample(q, 0.0).y
			if g > top:
				top = g
				best = q
	return best
