extends SceneTree
## Room % and its sub-rows never disagree: DSMolds.pct floors and shows 100 only when complete; with one patch of the
## room still unfinished the room and every row read below 100; when all are done the room reads 100 and no row is left.
## Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()


func _initialize() -> void:
	_check(DSMolds.pct(0.996) == 99 and DSMolds.pct(0.999999) == 99 and DSMolds.pct(1.0) == 100 and DSMolds.pct(0.5) == 50, "pct arredonda para baixo e só dá 100 quando completo")
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	var robot: Robot = room.robot
	robot.forced_input = Vector2.ZERO
	var hud: CleanHud = room.hud
	var patches := get_nodes_in_group(FloorPatch.GROUP)
	var here: FloorPatch = null
	for p: FloorPatch in patches:
		if p.area == "Casa" and not p.waxable and not p.grass:
			here = p
			break
	_check(here != null, "a casa tem uma sala de piso comum")
	if here == null:
		return _end()
	var mates: Array[FloorPatch] = []
	for p: FloorPatch in patches:
		if p.area == here.area and p.display_name == here.display_name:
			mates.append(p)
	robot.global_position = here.global_position + Vector3(0.0, 0.2, 0.0)
	robot.velocity = Vector3.ZERO
	for i in 30:
		await process_frame
	for k in mates.size() - 1:  # all but one finished
		mates[k]._complete()
	for i in 20:
		await process_frame
	var pct: int = int(hud.report.get("pct", -1))
	_check(pct >= 0 and pct < 100, "com uma parte da sala por fazer a sala marca menos de 100 (%d)" % pct)
	for v in hud.rows_pct():
		_check(v < 100, "nenhuma linha marca 100 enquanto a sala não está completa (%d)" % v)
	mates[mates.size() - 1]._complete()
	for i in 40:
		await process_frame
	pct = int(hud.report.get("pct", -1))
	_check(pct == 100 or pct == 99, "sala completa: %d" % pct)  # stuck things may still hold it at 99
	if pct == 100:
		_check(hud.rows_pct().is_empty(), "sala em 100 não tem mais linhas de sub-tarefa")
	else:
		for v in hud.rows_pct():
			_check(v < 100, "sala em 99: nenhuma linha marca 100")
	# the left card stays compact and on screen, in a room and at the base, at both resolutions
	var card_h := {}
	for at_base in [false, true]:
		if at_base:
			for st in get_nodes_in_group(&"water_station"):
				robot.global_position = (st as Node3D).global_position + Vector3(-0.1, 0, 0)
				robot.velocity = Vector3.ZERO
		for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			root.size = sz
			for i in 30:
				await process_frame
			var r := hud.card.get_global_rect()
			_check(root.get_visible_rect().encloses(r), "o painel esquerdo cabe na tela (%s, base=%s) %s" % [sz, at_base, r])
			_check(absf(r.size.x - CleanHud.CARD_W) < 1.0, "painel esquerdo com largura fixa (%.0f)" % r.size.x)
			_check(r.size.y <= 470.0, "painel esquerdo compacto (%.0f px de altura, base=%s)" % [r.size.y, at_base])
	root.size = Vector2i(1280, 720)
	room.queue_free()
	await process_frame
	await _pet()
	for path in ["res://scenes/levels/casa.tscn", "res://scenes/levels/fase1.tscn", "res://scenes/levels/kitnet.tscn", "res://scenes/levels/mercadinho.tscn"]:
		await _audit(path)
	_end()


## Every part that counts (patch dirt kinds, wax, stuck things, dirty rugs) holds its room below 100.
func _audit(path: String) -> void:
	var room: Node = load(path).instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	var hud: CleanHud = room.hud
	var patches := get_nodes_in_group(FloorPatch.GROUP)
	for p: FloorPatch in patches:
		if not p.done:
			p._complete()
	for i in 30:
		await process_frame
	for key: String in hud.rooms_report:
		var blockers := 0
		var parts := PackedStringArray()
		var waxable := false
		for p: FloorPatch in patches:
			if p.area + "/" + p.display_name != key:
				continue
			for k in p.kind_amounts():
				if not parts.has(str(k)):
					parts.append(str(k))
			if p.waxable and not p.waxed:
				waxable = true
			for s: StuckSpot in get_nodes_in_group(StuckSpot.GROUP):
				if p.contains(s.global_position, 0.05):
					blockers += 1
					parts.append("grudado:" + str(s.kind))
			for r: Rug in get_nodes_in_group(Rug.GROUP):
				if not r.done and p.contains(r.global_position, 0.0):
					blockers += 1
					parts.append("tapete")
		if waxable:
			parts.append("cera")
		var pc: int = hud.rooms_report[key]["pct"]
		print("SALA ", path.get_file(), " ", key, " ", pc, "% partes: ", ", ".join(parts))
		_check((pc == 100) == (blockers == 0 and not waxable), "%s marca %d%% mas tem partes pendentes: %s" % [key, pc, ", ".join(parts)])
	room.queue_free()
	await process_frame


## Pet mess counts as dirt in the room it started in: all floors clean, the room still reads under 100, with a "Pelos" row
## (hair + fluff merged); the overview counts it too; a room without pet mess is unaffected.
func _pet() -> void:
	var room: Node = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 40:
		await process_frame
	var hud: CleanHud = room.hud
	var robot: Robot = room.robot
	robot.forced_input = Vector2.ZERO
	var target: FloorPatch = null
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if p.area == "Casa" and not p.waxable and not p.grass and target == null:
			target = p
	var pm := PetMess.attach_room(room, target.display_name, &"gato", 7)
	_check(pm != null, "PetMess anexou na sala")
	for p: FloorPatch in get_nodes_in_group(FloorPatch.GROUP):
		if not p.done:
			p._complete()
	robot.global_position = target.global_position + Vector3(0.0, 0.2, 0.0)
	robot.velocity = Vector3.ZERO
	for i in 60:
		await process_frame
	var k: Dictionary = pm.kinds_in(Rect2(target.global_position.x - target.size.x * 0.5, target.global_position.z - target.size.y * 0.5, target.size.x, target.size.y))
	_check((k[&"pelo"] as Vector2i).y + (k[&"bolinha"] as Vector2i).y + (k[&"patinha"] as Vector2i).y > 0, "a bagunça do pet nasceu na sala")
	var pct := int(hud.report.get("pct", -1))
	_check(pct >= 0 and pct < 100, "com pelos no chão a sala marca menos de 100 (%d)" % pct)
	_check(hud._kind_rows.has(&"pelo") or hud._kind_rows.has(&"patinha"), "a linha Pelos / Patinhas aparece na sala")
	var rep: Dictionary = hud.rooms_report.get(target.area + "/" + target.display_name, {})
	_check(int(rep.get("pct", 100)) < 100 and int(rep.get("blockers", 0)) > 0, "a visão geral também conta a bagunça do pet")
	room.queue_free()
	await process_frame


func _end() -> void:
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
