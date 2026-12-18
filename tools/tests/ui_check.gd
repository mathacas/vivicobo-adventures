extends SceneTree
## Design System layout check (scenes/test/design_system.tscn): at 1280x720 and 1920x1080 every mold stays
## inside the screen, cards keep their fixed size, list rows share one height and width, parameter values sit in
## one column, swatch cells in a grid. Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()


func _initialize() -> void:
	var ds: Control = load("res://scenes/test/design_system.tscn").instantiate()
	root.add_child(ds)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for i in 4:
			await process_frame
		_layout(ds, sz)
	await _hint_bar()
	await _oficina_tabs()
	await _hud_corners()
	await _wallet_digits()
	await _pause_pages()
	await _pause_focus()
	await _contract_overlay()
	await _missing_warning()
	await _battery_badge()
	await _contratos_long()
	await _finish_flow()
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()


func _layout(ds: Control, sz: Vector2i) -> void:
	var screen := root.get_visible_rect()
	var tag := " (%s)" % str(sz)
	var molds := get_nodes_in_group(DSMolds.GROUP)
	_check(molds.size() >= 5, "o mostruário tem os moldes" + tag)
	for m: Control in molds:
		if not m.visible:
			continue
		var r := m.get_global_rect()
		_check(screen.grow(-HudStyle.SAFE * 0.5).encloses(r), "%s dentro da tela%s %s" % [m.name, tag, str(r)])
		_check(m.get_combined_minimum_size().x <= m.size.x + 0.5 and m.get_combined_minimum_size().y <= m.size.y + 0.5,
			"%s não cresce além do tamanho fixo%s" % [m.name, tag])
	var rows := _find_all(ds, func(n: Node) -> bool: return n is PanelContainer and (n as Control).custom_minimum_size.y == DSMolds.ROW_H)
	var widths := {}
	for r: Control in rows:
		widths[snappedf(r.size.x, 0.5)] = true
		_check(absf(r.size.y - DSMolds.ROW_H) < 0.5, "linha da lista com altura fixa%s (%.1f)" % [tag, r.size.y])
	_check(widths.size() == 1 and not rows.is_empty(), "linhas da lista com a mesma largura%s %s" % [tag, str(widths.keys())])
	var prows := _find_all(ds, func(n: Node) -> bool: return n is PanelContainer and (n as Control).custom_minimum_size.y == DSMolds.PARAM_H)
	for r: Control in prows:
		_check(absf(r.size.y - DSMolds.PARAM_H) < 0.5, "linha de parâmetro com altura fixa%s (%.1f)" % [tag, r.size.y])
	var ends := {}
	for r: Control in _find_all(ds, func(n: Node) -> bool: return n is PanelContainer and (n as Control).custom_minimum_size.y == DSMolds.PARAM_H):
		var h := r.get_child(0) as Control
		ends[snappedf((h.get_child(1) as Control).get_global_rect().end.x, 0.5)] = true
	_check(ends.size() == 1, "valores dos parâmetros numa coluna só%s %s" % [tag, str(ends.keys())])
	var grid: GridContainer = _find_all(ds, func(n: Node) -> bool: return n is GridContainer)[0]
	var xs := {}
	var ys := {}
	for cell: Control in grid.get_children():
		xs[snappedf(cell.global_position.x, 0.5)] = true
		ys[snappedf(cell.global_position.y, 0.5)] = true
	_check(xs.size() == grid.columns, "grade de cores com %d colunas alinhadas%s" % [grid.columns, tag])
	_check(ys.size() == ceili(float(grid.get_child_count()) / grid.columns), "grade de cores com linhas alinhadas%s" % tag)


## The bottom hint bar stays inside the SAFE margins for keyboard and pads, every tool, at the base or not.
## The Oficina card keeps ONE size on every tab (a card never resizes with its content), at both resolutions.
func _oficina_tabs() -> void:
	var o: Oficina = load("res://scenes/ui/oficina.tscn").instantiate()
	root.add_child(o)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		var sizes := []
		for t in o.TABS.size():
			o.set_tab(t)
			for i in 6:
				await process_frame
			sizes.append(o.card.size)
			_one_wallet("Oficina aba %d" % t)
			_check(root.get_visible_rect().grow(-HudStyle.SAFE).encloses(o.card.get_global_rect()), "Oficina aba %d cabe na margem (%s)" % [t, sz])
		for z in sizes:
			_check(z.is_equal_approx(sizes[0]) and z.is_equal_approx(Vector2(Oficina.CARD_W, Oficina.CARD_H)), "Oficina: o cartão muda de tamanho entre abas %s (%s)" % [str(sizes), sz])
	root.size = Vector2i(1280, 720)
	o.queue_free()
	await process_frame


## A very long contract: the card keeps its size at both resolutions, the task list scrolls (stick / wheel code path), the tag balloon shows.
func _contratos_long() -> void:
	var E: Node = root.get_node("/root/Economy")
	var c: Contratos = load("res://scenes/ui/contratos.tscn").instantiate()
	var k := ContractCatalog.generate(77, {"size": "G", "owned_tools": [&"aspirador"]})
	k.email = "Oi! ".repeat(80)
	k.client = "Família Muito Comprida de Sobrenome Enorme"
	for i in 14:
		k.tasks.append({"id": &"extra%d" % i, "text": "Uma tarefa extra com um texto bem comprido número %d para cortar" % i, "tool": &"cera", "required": i % 2 == 0, "pay": 0.1, "locked": i % 3 == 0})
	c.contracts.append(k)
	c.contracts.append(ContractCatalog.generate(78, {"size": "P"}))
	root.add_child(c)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for i in 8:
			await process_frame
		_check(c._detail_card.size.is_equal_approx(Vector2(Contratos.CARD_W, Contratos.CARD_H)), "Contratos: cartão com tamanho fixo mesmo com contrato longo (%s) %s" % [sz, str(c._detail_card.size)])
		_check(root.get_visible_rect().grow(-HudStyle.SAFE * 0.5).encloses(c._detail_card.get_global_rect()), "Contratos: o cartão cabe na tela (%s)" % sz)
		_check(c.scroll_max() > 50.0, "Contratos: a lista de tarefas rola (%.0f) (%s)" % [c.scroll_max(), sz])
		c.scroll_by(200.0)
		_check(c._scroll.scroll_vertical > 0, "Contratos: scroll_by (direcional direito / roda) move a lista")
		c.scroll_by(-5000.0)
		_check(c._scroll.scroll_vertical == 0, "Contratos: o scroll trava no topo")
		c.scroll_by(99999.0)
		_check(is_equal_approx(float(c._scroll.scroll_vertical), c.scroll_max()), "Contratos: o scroll trava no fim")
		c.scroll_by(-99999.0)
	# a short contract keeps the same size
	c.sel = 1
	c._render()
	for i in 6:
		await process_frame
	_check(c._detail_card.size.is_equal_approx(Vector2(Contratos.CARD_W, Contratos.CARD_H)), "Contratos: contrato curto, mesmo tamanho")
	# focus: right enters the tags (balloon), X jumps to the button
	c.sel = 0
	c.focus = Contratos.Focus.LIST
	c._render()
	c._side(1)
	for i in 8:
		await process_frame
	var tags: Array = c.current().get("tags", [])
	if not tags.is_empty():
		_check(c.focus == Contratos.Focus.TAGS and c._balloon != null, "Contratos: a tag focada mostra o balão")
	c.focus = Contratos.Focus.LIST
	c._accept()
	_check(c.focus == Contratos.Focus.ACCEPT, "Contratos: X leva ao botão Aceitar")
	root.size = Vector2i(1280, 720)
	c.queue_free()
	await process_frame


## "Finalizar contrato" inside a level (a CanvasLayer): the confirm and the results are centered and inside the screen at both
## resolutions (they used to open at the top-left, cropped); under 100% the confirm lists what is left and focuses "Voltar a limpar".
func _finish_flow() -> void:
	var E: Node = root.get_node("/root/Economy")
	var keep: String = E.path
	E.path = "user://__ui_finish.cfg"
	E.reset()
	var room: Node = load("res://scenes/levels/fase1.tscn").instantiate()
	root.add_child(room)
	current_scene = room
	for i in 40:
		await process_frame
	E.active_contract = ContractCatalog.generate(9, {"size": "M"})
	var su: StationUi = room.find_child("StationUi", true, false)
	su.change_scene = false
	su.open_finish()
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for i in 10:
			await process_frame
		var fc: FinishConfirm = su.layer.get_child(0)
		_check(fc is FinishConfirm and fc.size.x > 1000.0, "finalizar: a tela cobre a viewport (%s) %s" % [sz, str(fc.size)])
		var r := fc.card.get_global_rect()
		var vr := root.get_visible_rect()
		_check(vr.grow(-HudStyle.SAFE).encloses(r) and absf(r.get_center().x - vr.size.x * 0.5) < 4.0 and absf(r.get_center().y - vr.size.y * 0.5) < 4.0, "finalizar: o cartão está centrado e dentro da margem (%s) %s" % [sz, str(r)])
		_one_wallet("finalizar %s" % sz)
		_check(fc.sel == 1 and not fc.missing_rooms.is_empty(), "finalizar sujo: lista o que falta e o foco começa em 'Voltar a limpar' (%s)" % str(fc.missing_rooms))
	fc_results(su, room)
	su.close()
	room.queue_free()
	E.reset()
	E.path = keep
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://__ui_finish.cfg"))
	root.size = Vector2i(1280, 720)
	await process_frame


func fc_results(su: StationUi, _room: Node) -> void:
	su._show_results()
	var rs: Resultado = su.layer.get_child(0)
	_check(rs.size.x > 1000.0 and rs.rooms.size() > 0, "resultado: cobre a viewport e traz os cômodos feitos / por fazer")
	rs._accept()


## HUD corners (human): tokens + objective top right, the radio pill bottom right, all inside SAFE at both resolutions.
func _hud_corners() -> void:
	var room: Node = load("res://scenes/levels/fase1.tscn").instantiate()
	root.add_child(room)
	current_scene = room
	for i in 50:
		await process_frame
	var hud: CleanHud = room.hud
	var np: NowPlaying = room.find_children("*", "NowPlaying", true, false)[0]
	np.show_track("Rádio Teste", "Uma música com nome bem comprido para testar o corte", "Artista")
	var coins: CoinCounter = CoinCounter.shared()
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for i in 40:
			await process_frame
		var safe := root.get_visible_rect().grow(-HudStyle.SAFE + 1.0)
		var cr := coins.get_global_rect()
		var gr: Rect2 = hud.card.get_global_rect()
		var nr := np.get_global_rect()
		var vr := root.get_visible_rect()
		_check(coins.visible and hud.card.visible, "carteira e objetivo aparecem (%s)" % sz)
		_check(safe.encloses(cr) and safe.encloses(gr) and safe.encloses(nr), "cantos do HUD dentro da margem (%s): %s %s %s" % [sz, cr, gr, nr])
		_check(cr.get_center().x > vr.size.x * 0.5 and gr.get_center().x < vr.size.x * 0.5, "carteira à direita, objetivo único à esquerda (%s)" % sz)
		_check(absf(cr.end.x - (vr.size.x - HudStyle.SAFE)) < 1.5 and absf(cr.position.y - HudStyle.SAFE) < 1.5, "a carteira ancora na margem direita-topo (%s): %s" % [sz, cr])
		_check(nr.get_center().y > vr.size.y * 0.6 and nr.get_center().x > vr.size.x * 0.5, "o rádio fica embaixo à direita (%s)" % sz)
	root.size = Vector2i(1280, 720)
	room.queue_free()
	await process_frame


func _hint_bar() -> void:
	var hb := HintBar.new()
	hb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hb.offset_bottom = -HudStyle.SAFE
	hb.has_scan = true
	root.add_child(hb)
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for dev in [HintBar.Device.KEYS, HintBar.Device.XBOX, HintBar.Device.PS]:
			for prod in DirtKinds.PRODUCTS:
				for base in [false, true]:
					hb.device = dev
					hb.product = prod
					hb.at_base = base
					hb._rebuild()
					await process_frame
					await process_frame
					for pill in hb.get_children():  # no empty container ever shows
						if pill is Control and pill.visible:
							var n := 0
							for g in (pill as Control).find_children("*", "Label", true, false):
								if (g as Label).is_visible_in_tree() and not (g as Label).text.is_empty():
									n += 1
							_check(n > 0, "barra de dicas sem pílula vazia (dev %d, %s)" % [dev, prod])
					var r := hb.get_global_rect()
					var screen := root.get_visible_rect()
					var ok := r.position.x >= HudStyle.SAFE - 1.0 and r.end.x <= screen.size.x - HudStyle.SAFE + 1.0 \
						and r.end.y <= screen.size.y - HudStyle.SAFE + 1.0 and r.position.y >= 0.0
					_check(ok, "barra de dicas dentro da margem (%s, dev %d, %s, base %s) %s" % [sz, dev, prod, base, r])
	hb.queue_free()


func _find_all(n: Node, pred: Callable) -> Array:
	var out: Array = []
	if pred.call(n):
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_all(c, pred))
	return out


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


## Wallet (DS mold): the right edge never moves while the number grows to the left up to 5 digits; past 5 the width stops.
func _wallet_digits() -> void:
	var E: Node = root.get_node("/root/Economy")
	var was: int = E.coins
	var w := CoinCounter.new()
	w.showcase = true
	root.add_child(w)
	var rects := {}
	for n in [1, 99999, 9999999]:
		E.coins = n
		w._on_coins(n)
		w._shown = float(n)
		w._set_text(str(n))
		for i in 6:
			await process_frame
		rects[n] = w._pill.get_global_rect()
	var r1: Rect2 = rects[1]
	var r5: Rect2 = rects[99999]
	var r7: Rect2 = rects[9999999]
	_check(absf(r1.end.x - r5.end.x) < 1.5 and absf(r1.end.x - r7.end.x) < 1.5, "carteira: a borda direita fica parada com 1, 5 e 7 dígitos")
	_check(r5.size.x > r1.size.x and r5.position.x < r1.position.x, "carteira: cresce para a esquerda até 5 dígitos")
	_check(absf(r7.size.x - r5.size.x) < 70.0 and r7.position.x >= HudStyle.SAFE, "carteira: acima de 5 dígitos a largura para (texto encolhe)")
	E.coins = was
	w.queue_free()


## Pause menu: one fixed card size on every page, the stage list in a "Selecionar fase" submenu, the active contract beside it.
func _pause_pages() -> void:
	var E: Node = root.get_node("/root/Economy")
	var was: Dictionary = E.active_contract
	E.active_contract = ContractCatalog.generate(1, {"size": "M"})
	var pm := PauseMenu.new()
	root.add_child(pm)
	for i in 3:
		await process_frame
	pm.open()
	for i in 20:
		await process_frame
	var s_main: Vector2 = pm._card.size
	_check(s_main.is_equal_approx(Vector2(PauseMenu.CARD_W, PauseMenu.CARD_H)), "pausa: cartão de tamanho fixo %s" % s_main)
	_check(pm._contract_card != null and pm._contract_card.size.is_equal_approx(s_main), "pausa: contrato ativo ao lado, mesmo tamanho")
	_one_wallet("pausa")
	pm._show_stages()
	for i in 6:
		await process_frame
	_check(pm._card.size.is_equal_approx(s_main) and pm._rows.size() == Levels.LIST.size() + 1, "pausa: Selecionar fase mantém o tamanho e lista as fases (%s, %d linhas)" % [pm._card.size, pm._rows.size()])
	var vr := root.get_visible_rect().grow(-HudStyle.SAFE + 1.0)
	_check(vr.encloses(pm._card.get_global_rect()) and vr.encloses(pm._contract_card.get_global_rect()), "pausa: os dois cartões cabem na margem")
	pm._show_main()
	_check(pm._page == &"main", "voltar leva ao menu principal da pausa")
	pm.close()
	E.active_contract = was
	pm.queue_free()


var _wallet_rect := Rect2()
## ONE wallet on screen: exactly one visible CoinCounter in the tree, always at the same rect (human: two stacked over the base menu).
func _one_wallet(ctx: String) -> void:
	var n := 0
	var r := Rect2()
	for w in root.find_children("*", "CoinCounter", true, false):
		if (w as Control).is_visible_in_tree() and w != null and w.get_parent() is CanvasLayer:
			n += 1
			r = (w as CoinCounter)._pill.get_global_rect()
	_check(n == 1, "carteira: exatamente uma visível (%s): %d" % [ctx, n])
	if _wallet_rect.size == Vector2.ZERO or root.size != _wallet_size:
		_wallet_rect = r
		_wallet_size = root.size
	_check(absf(r.end.x - _wallet_rect.end.x) < 1.5 and absf(r.position.y - _wallet_rect.position.y) < 1.5, "carteira: sempre no mesmo lugar (%s)" % ctx)
var _wallet_size := Vector2i.ZERO



## Pause: right moves the focus into the contract card (tags), left comes back; the radio is blocked while paused.
func _pause_focus() -> void:
	var E: Node = root.get_node("/root/Economy")
	var was: Dictionary = E.active_contract
	E.active_contract = ContractCatalog.generate(1, {"size": "M"})
	var pm := PauseMenu.new()
	root.add_child(pm)
	for i in 3:
		await process_frame
	pm.open()
	for i in 6:
		await process_frame
	_check(pm._contract_card != null and not pm._in_card, "pausa: o foco começa no menu")
	pm._side(1)
	_check(pm._in_card and pm._contract_card.tag_sel == 0, "pausa: direita leva o foco às tags do contrato")
	pm._side(-1)
	_check(not pm._in_card and pm._contract_card.tag_sel == -1, "pausa: esquerda volta ao menu")
	_check(TimeFlow.is_held(), "pausa: o jogo e o rádio ficam bloqueados (TimeFlow preso)")
	pm.close()
	E.active_contract = was
	pm.queue_free()


## L3 / K overlay: the same card over the game, time held while open, released on close.
func _contract_overlay() -> void:
	var E: Node = root.get_node("/root/Economy")
	var was: Dictionary = E.active_contract
	E.active_contract = ContractCatalog.generate(1, {"size": "M"})
	var ov := ContractOverlay.new()
	root.add_child(ov)
	for i in 8:
		await process_frame
	_check(ov.card != null and TimeFlow.is_held(ContractOverlay.REASON), "overlay do contrato: mostra o cartão e segura o tempo")
	_check(root.get_visible_rect().grow(-HudStyle.SAFE).encloses(ov.card.get_global_rect()), "overlay do contrato cabe na margem")
	ov.close()
	await process_frame
	_check(not TimeFlow.is_held(ContractOverlay.REASON), "fechar o overlay solta o tempo")
	E.active_contract = was


## Missing-tools warning (shared by every contract card) + the keycap for a key the prompt set lacks.
func _missing_warning() -> void:
	var c := ContractCatalog.generate(3, {"size": "M", "owned_tools": [&"aspirador"]})
	var n := DSMolds.lacking_count(c)
	var note := DSMolds.missing_note(c)
	_check((n > 0) == (note != null), "aviso de ferramenta faltando existe só quando falta algo (%d)" % n)
	if note:
		var txt := ""
		for l in note.find_children("*", "Label", true, false):
			txt += (l as Label).text + "|"
		_check(txt.contains("Você não tem:") and (txt.contains("não chega a 100%") or txt.contains("bônus indisponível") or txt.contains("Sabão Plus")), "o aviso diz o que falta e o que custa: %s" % txt)
	var row := DSMolds.contract_row(c, false, false)
	root.add_child(row)
	await process_frame
	_check(n == 0 or not row.find_children("*", "TextureRect", true, false).is_empty(), "a linha da lista mostra o cadeado compacto")
	row.queue_free()
	var hb := HintBar.new()
	hb.has_contract = true
	root.add_child(hb)
	await process_frame
	_check(not hb.find_children("*", "Control", true, false).filter(func(x: Node) -> bool: return x is HintBar.KeyCap).is_empty(), "tecla K sem glifo: cai no keycap desenhado")
	hb.queue_free()


## Flashlight battery badge: hidden when off and full, shows once lit or draining, shakes when empty.
func _battery_badge() -> void:
	var b := BatteryBadge.new()
	root.add_child(b)
	for i in 30:
		await process_frame
	_check(not b.visible, "bateria some com a lanterna apagada e cheia")
	b.lit = true
	b.on_battery(40.0, 45.0)
	for i in 30:
		await process_frame
	_check(b.visible and b.modulate.a > 0.9, "bateria aparece com a lanterna acesa")
	b.on_battery(0.0, 45.0)
	b.on_empty()
	await process_frame
	_check(b._shake > 0.0 and b.value == 0.0, "bateria vazia treme")
	b.queue_free()
