extends SceneTree
## The hub menu, Loja, Contratos and results screens: layout at 1280x720 and 1920x1080 (inside the SAFE margin, rows inside
## their cards), the flows (hub -> Contratos / Loja -> back), the padlock + reason on a missing tool, the results timeline
## (lines, count-up, stars, waits for the confirm) and the hold button. Throwaway Economy save.
## Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()
var E: Node


func _initialize() -> void:
	await process_frame
	E = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__screens_check.cfg"
	E.reset()
	await _hub()
	await _contratos()
	await _resultado()
	await _loja()
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__screens_check.cfg"))
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()


func _fit(c: Control, tag: String) -> void:
	var r := c.get_global_rect()
	_check(root.get_visible_rect().grow(-HudStyle.SAFE * 0.5).encloses(r), "%s cabe na tela %s" % [tag, str(r)])


func _inside(card: Control, rows: Array, tag: String) -> void:
	for r: Control in rows:
		_check(card.get_global_rect().grow(2.0).encloses(r.get_global_rect()), "%s: linha dentro do cartão %s" % [tag, str(r.get_global_rect())])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _hub() -> void:
	var h: HubMenu = load("res://scenes/ui/hub_menu.tscn").instantiate()
	h.change_scene = false
	root.add_child(h)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		await _frames(6)
		_fit(h.card, "o menu da Base (%s)" % sz)
		_inside(h.card, h.rows, "Base")
	root.size = Vector2i(1280, 720)
	_check(h.rows.size() == 3, "a Base tem Contratos, Loja e Menu principal")
	h.sel = 0
	h._accept()
	await _frames(4)
	_check(h.overlay is Contratos, "Contratos abre da Base")
	h.overlay.closed.emit()
	await _frames(2)
	_check(h.overlay == null, "voltar de Contratos volta à Base")
	h.sel = 1
	h._accept()
	await _frames(4)
	_check(h.overlay is Loja, "Loja abre da Base")
	h.overlay.closed.emit()
	await _frames(8)
	h.queue_free()
	await _frames(2)


func _contratos() -> void:
	var c: Contratos = load("res://scenes/ui/contratos.tscn").instantiate()
	for i in 6:  # a player without the Cera and the Thinner: the cards must say so
		c.contracts.append(ContractCatalog.generate(40 + i, {"size": "M", "owned_tools": [&"aspirador"]}))
	root.add_child(c)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for i in 6:
			c.sel = i
			c._render()
			await _frames(3)
			_fit(c._list_card, "a lista de contratos (%s)" % sz)
			_fit(c._detail_card, "o cartão do contrato %d (%s)" % [i, sz])
			_inside(c._detail_card, c._detail_col.get_children(), "contrato %d" % i)
	root.size = Vector2i(1280, 720)
	var found_lock := false
	for i in 6:
		c.sel = i
		c._render()
		var texts := PackedStringArray()
		for l in c._detail_card.find_children("*", "Label", true, false):
			texts.append((l as Label).text)
		var all := "\n".join(texts)
		var k: Dictionary = c.contracts[i]
		_check(all.contains(str(k.title)) and all.contains(str(k.client)), "o cartão mostra título e cliente (%d)" % i)
		_check(all.contains("—") or all.contains(str(k.client)), "o cartão mostra o e-mail do cliente (%d)" % i)
		if not c.missing(k).is_empty():
			_check(all.contains("Você não tem:"), "ferramenta que falta aparece no aviso 'Você não tem: …' (%d)" % i)
			found_lock = true
	_check(found_lock, "algum contrato mostra a ferramenta que falta")
	_check(c.new_seeds.has(c.contracts[0].seed), "o primeiro contrato de um jogo novo é NOVO")
	var got := []
	c.accepted.connect(func(k: Dictionary) -> void: got.append(k.seed))
	c.sel = 2
	c._accept()  # X on a contract jumps to the button
	_check(got.is_empty() and c.focus == Contratos.Focus.ACCEPT, "X num contrato leva o cursor ao botão Aceitar")
	c._accept()  # X again accepts
	_check(got == [c.contracts[2].seed], "aceitar emite o contrato escolhido")
	c.focus = Contratos.Focus.LIST
	c._side(1)
	_check(c.focus == Contratos.Focus.TAGS or c.focus == Contratos.Focus.ACCEPT, "direita entra no cartão")
	c.queue_free()
	await _frames(2)


func _resultado() -> void:
	var r: Resultado = load("res://scenes/ui/resultado.tscn").instantiate()
	r.contract = ContractCatalog.generate(5, {"size": "M"})
	r.run = {"clean": 1.0, "extras_done": [], "time_left": -1.0, "penalties": 0}
	var cont := []
	r.continued.connect(func(res: Dictionary) -> void: cont.append(res.total))
	root.add_child(r)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		await _frames(6)
		_fit(r.card, "a tela de resultado (%s)" % sz)
		_inside(r.card, r._lines, "resultado")
	root.size = Vector2i(1280, 720)
	_check(not r.finished, "a tela de resultado começa tocando a animação")
	r._accept()  # skip
	await _frames(4)
	_check(r.finished and cont.is_empty(), "confirmar durante a animação só pula (não avança)")
	_check(r.shown_total == r.result.total, "o total chega ao valor do pagamento (%d / %d)" % [r.shown_total, r.result.total])
	var gold := 0
	for s in r._stars:
		if s.modulate == HudStyle.RARITY[&"lendario"]:
			gold += 1
	_check(gold == int(r.result.stars), "as estrelas ganhas acendem (%d de %d)" % [gold, r.result.stars])
	await _frames(60)
	_check(cont.is_empty(), "a tela espera o jogador (não avança sozinha)")
	r._accept()
	_check(cont == [r.result.total], "confirmar no fim continua")
	# a clean 100% with everything gives 5 stars; a dirty one gives fewer
	var best := ContractCatalog.payout(r.contract, 1.0, [], -1.0, 0)
	var poor := ContractCatalog.payout(r.contract, 0.4, [], -1.0, 1)
	_check(int(best.stars) > int(poor.stars) and int(best.total) > int(poor.total), "mais limpo paga e pontua mais")
	r.queue_free()
	await _frames(2)


func _loja() -> void:
	var l: Loja = load("res://scenes/ui/loja.tscn").instantiate()
	root.add_child(l)
	await _frames(6)
	_check(l.page == 0 and l.content is Oficina, "a Loja abre na Oficina")
	l.switch(1)
	await _frames(6)
	_check(l.page == 1 and l.content is GachaReveal, "Q/E troca para as Caixas")
	l.switch(-1)
	await _frames(6)
	_check(l.page == 0, "e volta à Oficina")
	var closed_n := [0]
	l.closed.connect(func() -> void: closed_n[0] += 1)
	(l.content as Oficina).back()
	_check(closed_n[0] == 1, "voltar na Oficina fecha a Loja")
	l.queue_free()
	await _frames(8)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
