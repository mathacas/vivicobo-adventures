extends SceneTree
## Pause menu level switch: casa -> Fase 1 -> casa through the menu, then "Reiniciar fase". Each
## time: the tree runs again (TimeFlow released), the old level is freed, the new one is the current
## scene with a robot and a current camera.
## Prints "RESULTADO: ok" or "FALHA <what>" lines.

var _fails := PackedStringArray()


func _initialize() -> void:
	change_scene_to_file(Levels.LIST[0].scene)
	await _settle()
	await _via_menu(func(m: PauseMenu) -> void: m._go(Levels.LIST[1].scene), Levels.LIST[1].scene, "casa -> fase 1")
	await _via_menu(func(m: PauseMenu) -> void: m._go(Levels.LIST[0].scene), Levels.LIST[0].scene, "fase 1 -> casa")
	await _via_menu(func(m: PauseMenu) -> void: m._restart(), Levels.LIST[0].scene, "reiniciar fase")
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falhas" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)


func _via_menu(pick: Callable, expect: String, what: String) -> void:
	var old := current_scene
	var menus := old.find_children("*", "PauseMenu", true, false) if old else []
	_check(not menus.is_empty(), "%s: o nível tem menu de pausa" % what)
	if menus.is_empty():
		return
	var m: PauseMenu = menus[0]
	m.open()
	await process_frame
	_check(paused, "%s: menu aberto pausa o jogo" % what)
	pick.call(m)
	await _settle()
	_check(not paused, "%s: jogo despausado depois de trocar" % what)
	_check(not TimeFlow.is_held(PauseMenu.REASON), "%s: menu soltou a pausa" % what)
	_check(not is_instance_valid(old), "%s: nível antigo liberado" % what)
	var cur := current_scene
	_check(cur != null and cur.scene_file_path == expect, "%s: cena atual = %s (veio %s)" % [what, expect, cur.scene_file_path if cur else "nada"])
	if cur == null:
		return
	_check(cur.get(&"robot") != null and is_instance_valid(cur.get(&"robot")), "%s: tem robô" % what)
	var cam: Camera3D = cur.get(&"camera")
	_check(cam != null and cam == cur.get_viewport().get_camera_3d(), "%s: câmera do nível é a atual" % what)
	_check(root.get_child_count() > 0 and root.get_children().count(cur) == 1, "%s: um nível só na árvore" % what)


func _settle() -> void:
	for i in 10:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
		print("FALHA " + what)
