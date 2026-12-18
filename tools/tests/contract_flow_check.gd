extends SceneTree
## End to end: accept a contract (stored as the active one, the right level chosen), play its level, force it clean, "Finalizar
## contrato" (hold), the results (confirm skips, then confirms), the total paid once, the contract cleared and back at the hub menu.
## Throwaway Economy save. Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()
var E: Node


func _initialize() -> void:
	await process_frame
	E = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__flow_check.cfg"
	E.reset()
	await _run()
	TimeFlow.release(&"station_ui")
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__flow_check.cfg"))
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	# the mapping is data: every size has a level that exists, dark contracts pick the dark variant
	for sz in ["P", "M", "G"]:
		_check(ResourceLoader.exists(ContractFlow.scene_for({"size": sz})), "tamanho %s tem fase" % sz)
	_check(ContractFlow.scene_for({"size": "M", "dark": true}).contains("escura"), "contrato à noite usa a fase escura")
	# every level with a dock has the StationUi wired to the DockMenu signals
	for p in ["kitnet", "fase1", "fase1_escura", "mercadinho", "casa_gerada"]:
		var lv: Node = load("res://scenes/levels/%s.tscn" % p).instantiate()
		root.add_child(lv)
		await _frames(12)
		var dock := lv.get_tree().get_first_node_in_group(&"dock_menu") as DockMenu
		var ok := dock != null and lv.find_child("StationUi", true, false) != null
		if ok:
			ok = not dock.contract_finish_requested.get_connections().is_empty() and not dock.shop_requested.get_connections().is_empty() and not dock.contracts_requested.get_connections().is_empty()
		_check(ok, "%s: StationUi ligada ao DockMenu" % p)
		lv.queue_free()
		await _frames(30)
	var contract := ContractCatalog.generate(11, {"size": "M"})
	var scene := ContractFlow.accept(contract)
	_check(scene == ContractFlow.LEVEL_BY_SIZE["M"], "o contrato M vai para a fase mapeada")
	_check(int(E.active_contract.get("seed", 0)) == int(contract.seed), "o contrato aceito vira o ativo")
	E.save_progress()
	E.load_progress()
	_check(int(E.active_contract.get("seed", 0)) == int(contract.seed), "o contrato ativo sobrevive ao salvar e carregar")
	var level: Node = load(scene).instantiate()
	root.add_child(level)
	current_scene = level  # a level that is not the current scene counts as a preview and never pays
	await _frames(40)
	var rw := get_first_node_in_group(CleanRewards.GROUP) as CleanRewards
	_check(rw != null and int(rw.contract.get("seed", 0)) == int(contract.seed), "a fase recebeu o contrato")
	var su: StationUi = level.get_node_or_null("StationUi")
	_check(su != null, "a fase tem a StationUi")
	if su == null or rw == null:
		return
	su.change_scene = false
	var went := []
	su.went_to.connect(func(s: String) -> void: went.append(s))
	var dirty := rw.clean_fraction()
	var at_once := rw.result([], 30.0)  # delivered at once, time still left (human: paid 23 and 1 star)
	_check(dirty < 0.005 and int(at_once.total) == 0 and int(at_once.stars) == 0,
		"entregar sem limpar paga 0 e 0 estrelas (serviço %.0f%%, %d, %d estrelas)" % [dirty * 100.0, at_once.total, at_once.stars])
	# money moves only on delivery (human): cleaning half the contract shows "+N" previews, the wallet waits
	var wallet0: int = E.tokens
	var previews := [0]
	E.previewed.connect(func(a: int, _r: StringName, _p: Vector3) -> void: previews[0] += a)
	var all_p := get_nodes_in_group(FloorPatch.GROUP)
	for i in all_p.size() / 2:
		if not (all_p[i] as FloorPatch).done:
			(all_p[i] as FloorPatch)._complete()
	await _frames(20)
	_check(E.tokens == wallet0 and previews[0] > 0, "limpar metade do contrato não mexe na carteira (%d -> %d, prévia +%d)" % [wallet0, E.tokens, previews[0]])
	# force the level clean
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if not p.done:
			p._complete()
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		r.done = true
	for pm: PetMess in get_nodes_in_group(PetMess.GROUP):  # and the pet mess (test only: every piece marked gone)
		pm._s_t.fill(0.0)
		pm._t_t.fill(0.0)
		pm._p_hp.fill(0.0)
	await _frames(10)
	_check(rw.clean_fraction() > dirty and rw.clean_fraction() >= 0.99, "a fase está limpa (%.2f)" % rw.clean_fraction())
	var full := rw.result()
	var minus := (full.rows as Array).filter(func(r: Dictionary) -> bool: return r.kind == "loss" or r.kind == "partial")
	var bonus := (full.rows as Array).filter(func(r: Dictionary) -> bool: return r.kind == "bonus")
	var heavy: Dictionary = (full.measure.heavy as Dictionary).duplicate()
	heavy.erase(&"cera")  # wax is applied after the floor is clean: forcing the floors leaves the wood unwaxed
	_check(minus.is_empty() and int(full.total) >= int(contract.base_pay) and (heavy.is_empty() or not bonus.is_empty()),
		"100%% paga o contrato inteiro + bônus (total %d de %d, %d bônus, sujeira pesada %s)" % [full.total, contract.base_pay, bonus.size(), str(heavy.keys())])
	var rooms12 := []
	for r: Dictionary in full.measure.rooms:
		var k12 := {}
		for k: StringName in r.kinds:
			k12[k] = 0.12
		rooms12.append({"name": r.name, "task": r.task, "f": 0.12, "kinds": k12, "area": r.area})
	var p12 := ContractCatalog.payout(contract, {"rooms": rooms12, "heavy": {}}, [], -1.0, 0)
	_check(int(p12.total) <= int(contract.base_pay) * 0.02 and int(p12.stars) == 0,
		"12%% da casa paga quase nada (%d de %d, %d estrelas)" % [p12.total, contract.base_pay, p12.stars])
	var coins_before: int = E.tokens
	su.open_finish()
	await _frames(8)
	var fc: FinishConfirm = su.layer.get_child(0) if su.layer else null
	_check(fc is FinishConfirm and TimeFlow.is_held(&"station_ui"), "Finalizar contrato abre a confirmação e pausa a fase")
	if not fc is FinishConfirm:
		return
	fc.hold.hold(true, 0.2)
	fc.hold.hold(false, 0.1)
	_check(not su.layer.get_child(0) is Resultado, "soltar antes do fim não finaliza")
	for i in 10:
		fc.hold.hold(true, 0.1)
	await _frames(8)
	var res: Resultado = su.layer.get_child(0) if su.layer else null
	_check(res is Resultado, "segurar até o fim abre o resultado")
	if not res is Resultado:
		return
	_check(E.tokens == coins_before, "o pagamento só acontece depois de confirmar o resultado")
	res._accept()  # skip
	await _frames(4)
	_check(res.finished and E.tokens == coins_before, "confirmar durante a animação só pula")
	var total: int = res.result.total
	var full_line: int = int(res.result.total)
	_check(total > 0 and full_line >= int(res.contract.base_pay) and int(res.result.stars) >= 4,
		"fase limpa paga o serviço inteiro e dá estrelas (serviço %d de %d, total %d, %d estrelas)" % [full_line, res.contract.base_pay, total, res.result.stars])
	res._accept()
	await _frames(4)
	_check(E.tokens == coins_before + total and coins_before == wallet0, "os Tokens aumentaram só na entrega, pelo total do extrato: %d (de %d para %d)" % [total, wallet0, E.tokens])
	_check(E.active_contract.is_empty(), "o contrato ativo foi limpo")
	_check(went == [Levels.HUB_MENU], "voltou ao menu da Base: %s" % str(went))
	_check(not TimeFlow.is_held(&"station_ui"), "a fase volta a rodar")
	# a second finish with no active contract does not open anything
	su.open_finish()
	await _frames(4)
	_check(su.layer == null, "sem contrato ativo não abre a finalização")
	level.queue_free()
	await _frames(4)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
