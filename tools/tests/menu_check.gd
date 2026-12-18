extends SceneTree
## Main menu (scenes/main_menu.tscn): Começar / Continuar -> the save-slot screen (3 slots with date, % and Tokens), a used slot
## asks for a HOLD before it is erased, Continuar loads a used slot, the hub menu is where it goes, the options clamp.
## Layout at both resolutions on every panel. Backs up and restores the real slots and options.
## Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()
var _started: Array = []
var E: Node
const FILES := ["user://slot_1/progress.cfg", "user://slot_2/progress.cfg", "user://slot_3/progress.cfg", "user://slots.cfg", "user://options.cfg"]


func _initialize() -> void:
	await process_frame
	E = root.get_node("/root/Economy")
	E.test_slots = true  # this test writes the real slot files (backed up and restored below)
	var bak := {}
	for f in FILES:
		bak[f] = _read(f)
	var o_master := Options.master
	var keep_slot: int = E.slot
	await _run()
	for f in FILES:
		_write(f, bak[f])
	E.test_slots = false
	E.load_slot(keep_slot)
	Options.master = o_master
	Options.apply(false)
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()


func _run() -> void:
	for n in 3:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://slot_%d/progress.cfg" % (n + 1)))
	var m: MainMenu = _spawn()
	await process_frame
	_check(m.rows.size() == 3 and m.rows[0].text == "Começar", "sem save: Começar, Opções, Sair (Continuar nem existe)")
	_check(_row(m, "Continuar") == -1, "sem save o botão Continuar não existe")
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = sz
		for p in [MainMenu.Screen.MAIN, MainMenu.Screen.OPTIONS, MainMenu.Screen.SLOTS, MainMenu.Screen.CONFIRM]:
			m._show_panel(p)
			for i in 4:
				await process_frame
			var r := m.card.get_global_rect()
			_check(m.card.size.is_equal_approx(Vector2(MainMenu.CARD_W, MainMenu.CARD_H)), "o painel do menu tem UM tamanho em todas as páginas (%s, painel %d) %s" % [sz, p, str(m.card.size)])
			_check(root.get_visible_rect().grow(-HudStyle.SAFE).encloses(r), "o cartão do menu cabe na margem (%s, painel %d) %s" % [sz, p, r])
			_check(absf(m.card.size.x - MainMenu.CARD_W) < 1.0, "cartão com largura fixa (%.0f)" % m.card.size.x)
			for row in m.rows:
				_check(m.card.get_global_rect().encloses((row.box as Control).get_global_rect().grow(-2.0)), "linha dentro do cartão (%s)" % row.text)
	root.size = Vector2i(1280, 720)
	# Começar -> an empty slot starts a fresh game at once
	m._show_panel(MainMenu.Screen.MAIN)
	m.sel = _row(m, "Começar")
	m.press()
	await process_frame
	_check(m.panel == MainMenu.Screen.SLOTS and m.rows.size() == 4, "Começar abre a escolha de slot (3 slots + Voltar)")
	m.sel = 1  # slot 2
	m.press()
	await process_frame
	_check(_started == [[Levels.HUB_MENU, true]] and E.slot == 2, "um slot vazio começa um jogo novo no hub: %s slot %d" % [str(_started), E.slot])
	E.earn("menu_check", &"seed", 321, &"test")
	E.save_progress()
	m.queue_free()
	await process_frame
	# with a save: Continuar works, a used slot asks for a hold before it is erased
	_started.clear()
	m = _spawn()
	await process_frame
	_check(m.rows[0].text == "Continuar" and m.sel == 0, "com save: Continuar fica no topo e já tem o foco")
	var info: Array = E.slots()
	_check(info[1].used and info[1].tokens == 321 and info[1].date != "" and not info[0].used, "a lista de slots traz data e Tokens: %s" % str(info[1]))
	m.sel = _row(m, "Começar")
	m.press()
	m.sel = 1  # the used slot 2
	m.press()
	await process_frame
	_check(m.panel == MainMenu.Screen.CONFIRM and _started.is_empty(), "um slot usado pede confirmação")
	_check(FileAccess.file_exists("user://slot_2/progress.cfg"), "o slot segue intacto até confirmar")
	var hb: DSMolds.HoldButton = m.rows[0].hold
	hb.hold(true, 0.3)
	hb.hold(false, 0.2)
	_check(_started.is_empty() and hb.progress < 0.3, "soltar antes do fim não apaga")
	m.sel = 1  # Cancelar
	m.press()
	await process_frame
	_check(m.panel == MainMenu.Screen.SLOTS, "Cancelar volta aos slots")
	m._back()
	var note_ok := true
	for l in m.card.find_children("*", "Label", true, false):
		note_ok = note_ok and not (l as Label).text.contains("sem save")
	_check(note_ok, "com save, nenhuma linha diz 'sem save'")
	E.slot = 1  # not the current one: Continuar still finds the used slot
	m.sel = _row(m, "Continuar")
	m.press()
	await process_frame
	_check(_started == [[Levels.HUB_MENU, false]] and E.slot == 2 and E.coins == 321, "Continuar carrega direto o último slot usado (slot 2, 321 Tokens)")
	m.queue_free()
	await process_frame
	_started.clear()
	m = _spawn()
	await process_frame
	m.sel = _row(m, "Começar")
	m.press()
	m.sel = 1
	m.press()
	await process_frame
	hb = m.rows[0].hold
	for i in 10:
		hb.hold(true, 0.1)  # hold the whole second
	await process_frame
	_check(_started == [[Levels.HUB_MENU, true]] and E.coins == 0, "segurar apaga o slot e começa de novo")
	m.queue_free()
	await process_frame
	# options
	m = _spawn()
	await process_frame
	m.sel = _row(m, "Opções")
	m.press()
	await process_frame
	_check(m.panel == MainMenu.Screen.OPTIONS, "Opções abre o painel")
	m.sel = 0
	Options.master = 0.5
	m.adjust(1)
	_check(is_equal_approx(Options.master, 0.55), "direita sobe o volume em 5%%: %f" % Options.master)
	for i in 40:
		m.adjust(1)
	_check(Options.master == 1.0, "o volume trava em 100%")
	for i in 40:
		m.adjust(-1)
	_check(Options.master == 0.0, "o volume trava em 0%")
	var was := Options.fullscreen
	m.sel = 2
	m.adjust(1)
	_check(Options.fullscreen != was, "Tela cheia alterna")
	Options.fullscreen = false
	Options.apply()
	m.sel = 3
	m.press()
	await process_frame
	_check(m.panel == MainMenu.Screen.MAIN and FileAccess.file_exists(Options.PATH), "Voltar salva as opções e volta ao menu")
	m.queue_free()


func _row(m: MainMenu, text: String) -> int:
	for i in m.rows.size():
		if m.rows[i].text == text:
			return i
	return -1


func _spawn() -> MainMenu:
	var m: MainMenu = load("res://scenes/main_menu.tscn").instantiate()
	m.change_scene = false
	m.started.connect(func(scene: String, fresh: bool) -> void: _started.append([scene, fresh]))
	root.add_child(m)
	return m


func _read(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


func _write(path: String, bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
