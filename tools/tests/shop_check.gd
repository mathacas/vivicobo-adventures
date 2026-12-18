extends SceneTree
## Shop screens: BoxTable (counts, odds, always-new rolls, refund), the Oficina (states, confirm, buy, needs) and the
## gacha reveal (box -> opening -> reveal -> back), against a throwaway Economy save. Layout at 1280x720 and 1920x1080.
## Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()
var E: Node


func _initialize() -> void:
	await process_frame
	E = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__shop_check.cfg"
	E.reset()
	_table()
	await _oficina()
	await _gacha()
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__shop_check.cfg"))
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()


func _table() -> void:
	var by := {}
	var keys := {}
	for it in BoxTable.items():
		by[it.rarity] = int(by.get(it.rarity, 0)) + 1
		_check(not keys.has(it.key), "chave repetida " + it.key)
		keys[it.key] = true
		if it.kind == "acc":
			_check(RobotModel.ACCESSORIES[it.slot].has(it.id), "acessório que não existe: " + it.key)
		elif it.kind == "fin":
			_check(RobotModel.FINISHES.has(it.id), "acabamento que não existe: " + it.key)
		else:
			_check(RobotModel.PATTERNS.has(it.id), "estampa que não existe: " + it.key)
	_check(by.get(&"comum", 0) == 32 and by.get(&"raro", 0) == 14 and by.get(&"epico", 0) == 12 and by.get(&"lendario", 0) == 6, "contagem por raridade %s" % str(by))
	for t in BoxTable.ORDER:
		var s := 0
		for r in BoxTable.BOXES[t].odds:
			s += int(BoxTable.BOXES[t].odds[r])
		_check(s == 100, "as chances de %s somam %d" % [t, s])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var owned := {}
	for n in 300:  # open boxes until the roulette is empty: always new, never a repeat
		var res := BoxTable.roll(&"caixinha", func(k: String) -> bool: return owned.has(k), rng)
		for it in res.items:
			_check(not owned.has(it.key), "item repetido " + it.key)
			owned[it.key] = true
		if res.items.is_empty():
			break
	_check(owned.size() == BoxTable.items().size(), "a roleta esvazia (%d de %d)" % [owned.size(), BoxTable.items().size()])
	var full := BoxTable.roll(&"premium", func(_k: String) -> bool: return true, rng)
	_check(full.items.is_empty() and full.refund == 250, "tudo na mão: devolve os Tokens (%s)" % str(full.refund))
	for n in 40:
		for it in BoxTable.roll(&"premium", func(_k: String) -> bool: return false, rng).items:
			_check(it.rarity != &"comum", "a Premium não dá comum")


func _fit(c: Control, tag: String) -> void:
	var r := c.get_global_rect()
	_check(root.get_visible_rect().grow(-HudStyle.SAFE).encloses(r), "%s cabe na margem %s" % [tag, str(r)])


func _oficina() -> void:
	var o: Oficina = load("res://scenes/ui/oficina.tscn").instantiate()
	root.add_child(o)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for tabi in Oficina.TABS.size():
			o.set_tab(tabi)
			for i in 6:
				await process_frame
			_fit(o.card, "cartão da Oficina (%s, aba %d)" % [sz, tabi])
			for row in o._rows_nodes:
				_check(o.card.get_global_rect().encloses(row.get_global_rect().grow(-2.0)), "linha da Oficina dentro do cartão (aba %d)" % tabi)
	root.size = Vector2i(1280, 720)
	o.set_tab(0)
	_check(o.entry(&"tool_thinner").state == "poor", "sem Tokens o Thinner é 'poor'")
	o.press()
	_check(not o.confirming, "sem Tokens não abre a confirmação")
	E.earn("shop_check", &"seed", 1000, &"test")
	_check(o.entry(&"tool_thinner").state == "buy", "com Tokens o Thinner está à venda")
	o.set_tab(1)
	o.sel = 3  # tank_thinner needs the Thinner
	_check(o.entry(&"tank_thinner").state == "locked", "o tanque de Thinner pede o Thinner")
	o.press()
	_check(not o.confirming, "item bloqueado não abre a confirmação")
	o.set_tab(0)
	o.press()
	_check(o.confirming, "aceitar abre a confirmação")
	o.move(1)
	o.press()  # Voltar
	_check(not o.confirming and not E.owns(&"tool:thinner"), "Voltar na confirmação não compra")
	o.press()
	o.confirm_sel = 0
	var before: int = E.coins
	o.hold.hold(true, 0.2)
	o.hold.hold(false, 0.1)
	_check(not E.owns(&"tool:thinner"), "soltar o botão antes do fim não compra")
	for i in 10:
		o.hold.hold(true, 0.1)  # hold the whole second: Comprar
	for i in 4:
		await process_frame
	_check(E.owns(&"tool:thinner") and E.coins == before - 300, "comprar o Thinner gasta 300 e libera")
	_check(o.entry(&"tool_thinner").state == "owned", "o Thinner comprado vira 'owned'")
	o.set_tab(1)
	o.sel = 3
	_check(o.entry(&"tank_thinner").state == "buy", "comprado o Thinner, o tanque dele libera")
	o.sel = 0
	var lv: int = E.level_of(&"tank_agua")
	o.press()
	o.confirm_sel = 0
	for i in 10:
		o.hold.hold(true, 0.1)
	_check(E.level_of(&"tank_agua") == lv + 1, "o tanque sobe um nível")
	var closed_n := [0]
	o.closed.connect(func() -> void: closed_n[0] += 1)
	o.back()
	_check(closed_n[0] == 1, "Voltar na lista fecha a Oficina")
	o.queue_free()
	await process_frame


func _gacha() -> void:
	E.reset()
	var g: GachaReveal = load("res://scenes/ui/gacha_reveal.tscn").instantiate()
	g.speed = 40.0
	root.add_child(g)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for i in 6:
			await process_frame
		var screen := root.get_visible_rect()
		for c in g.get_children():
			pass
		var cards := g.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return (n as Control).custom_minimum_size == Vector2(DSMolds.BOX_W, DSMolds.BOX_H))
		_check(cards.size() == 3, "3 caixas na tela (%d)" % cards.size())
		for c: Control in cards:
			_check(screen.grow(-HudStyle.SAFE).encloses(c.get_global_rect()), "caixa cabe na margem (%s) %s" % [sz, str(c.get_global_rect())])
	root.size = Vector2i(1280, 720)
	_check(g.blocked(&"caixinha") != "", "sem Tokens a Caixinha está bloqueada")
	_check(not g.open_selected(), "sem Tokens não abre")
	_check(g.hold != null, "a compra da caixa é um botão de segurar")
	_check(g.blocked(&"dourada") == "Termine a Fase 1", "a Dourada pede terminar a Fase 1")
	E.earn("shop_check", &"seed", 1000, &"test")
	g.sel = 0
	var owned_before: int = E.owned.size()
	_check(g.open_selected(), "abre a Caixinha")
	_check(E.coins == 900, "a Caixinha custa 100 (%d)" % E.coins)
	_check(g.items.size() == 3 and E.owned.size() == owned_before + 3, "3 itens novos ganhos e guardados")
	_check(g.stage == GachaReveal.Stage.OPENING, "a caixa abre com animação")
	_check(g._parcel is BoxStage and (g._parcel as BoxStage).lid != null, "a abertura usa a caixa 3D com a tampa (Lid)")
	for i in 90:
		await process_frame
	_check(g.stage == GachaReveal.Stage.REVEAL, "depois da animação mostra o item (%d)" % g.stage)
	var card: Control = g._reveal_card
	if card:
		_fit(card, "cartão da revelação (1280x720)")
		root.size = Vector2i(1920, 1080)
		for i in 4:
			await process_frame
		_fit(card, "cartão da revelação (1920x1080)")
		root.size = Vector2i(1280, 720)
	if card:  # navigating the popup many times never adds buttons (human: D-pad down kept spawning Equipar / OK)
		for i in 10:
			g.move(1)
			await _frames(2)
		var nbtn := 0
		for ch in g._reveal_card.get_child(0).get_children():
			if str(ch.name).begins_with("Btn"):
				nbtn += 1
		_check(nbtn == 2, "revelação: navegar 10x mantém exatamente 2 botões (%d)" % nbtn)
		g.reveal_sel = 0
	var equipped := []
	g.equip_requested.connect(func(it: Dictionary) -> void: equipped.append(it.key))
	g.reveal_sel = 0
	g.press()  # Equipar the 1st
	await _frames(8)  # a RobotModel warms its finishes over a few frames: never free one younger than that
	_check(equipped.size() == 1 and g.item_i == 1, "Equipar avisa o item e passa ao próximo")
	g.reveal_sel = 1
	g.press()
	await _frames(8)
	g.press()
	await _frames(8)
	_check(g.stage == GachaReveal.Stage.PICK, "acabados os itens, volta às caixas")
	# skip the opening with a confirm
	g.speed = 1.0
	g.sel = 1
	_check(g.open_selected() and g.stage == GachaReveal.Stage.OPENING, "abre a Premium")
	g.press()  # confirm = skip
	await _frames(8)
	_check(g.stage == GachaReveal.Stage.REVEAL, "confirmar pula a animação")
	_check(g._reveal_card.find_child("Counter", true, false) != null or g.items.size() == 1, "caixa com vários itens mostra o contador 1/N")
	g.queue_free()
	await _frames(2)
	# a box with nothing new left: every slot gets its own refund card (never vanishes), the counter runs 1/3 .. 3/3
	for it: Dictionary in BoxTable.items():
		E.grant(StringName(it.key))
	var g2: GachaReveal = load("res://scenes/ui/gacha_reveal.tscn").instantiate()
	g2.speed = 40.0
	root.add_child(g2)
	await _frames(6)
	E.earn("shop_check", &"seed2", 1000, &"test")
	g2.sel = 0
	_check(g2.open_selected(), "abre a Caixinha com tudo já ganho")
	_check(g2.items.is_empty() and g2.refund_slots == 3, "3 espaços devolvidos (%d)" % g2.refund_slots)
	g2.press()
	await _frames(8)
	for n in 3:
		_check(g2.stage == GachaReveal.Stage.REVEAL and g2._is_refund_card(), "cartão de devolução %d/3 aparece" % (n + 1))
		var cnt := g2._reveal_card.find_child("Counter", true, false)
		_check(cnt != null, "o cartão de devolução mostra o contador")
		g2.press()
		await _frames(8)
	_check(g2.stage == GachaReveal.Stage.PICK, "depois dos 3 cartões volta às caixas")
	g2.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
