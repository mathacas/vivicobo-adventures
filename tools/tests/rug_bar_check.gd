extends SceneTree
## HUD rug bar (RugRow) on a 2-pass rug driven through the Rug API: soap -> scrub -> rinse, twice.
## The bar never goes backwards, sits exactly on the tick at the end of pass 1, and never passes it before
## the second pass starts soaping. Prints "RESULTADO: ok" or "FALHA <what>".
var _fails := PackedStringArray()


func _initialize() -> void:
	var room: Node3D = load("res://scenes/levels/casa.tscn").instantiate()
	root.add_child(room)
	for i in 10:
		await physics_frame
	var rug: Rug = null
	for r: Rug in get_nodes_in_group(Rug.GROUP):
		if r.wash_passes == 2 and not r.round_rug:
			rug = r
	_check(rug != null, "a casa tem um tapete de 2 lavagens")
	if rug == null:
		return _end()
	rug.reset_dirt()
	var row := RugRow.new()
	root.add_child(row)
	var pts := _grid(rug)
	var tick := 0.5
	var last := -1.0
	var back := 0
	for pass_i in 2:
		for step in 3:  # 0 soap, 1 scrub, 2 rinse (rinse twice: the foam goes in one or two sweeps)
			for rep in (3 if step == 2 else 1):
				if rug.wash_state().done != pass_i and pass_i < 1:
					break  # the pass already finished: no more rinsing into the next one
				for p in pts:
					match step:
						0: rug.add_soap(p, 0.17, 1.0)
						1: rug.scrub(p, 0.17, 1.0)
						2: rug.rinse(p, 0.17, 1.0)
					row.track(rug, 0.016)
					if row._frac < last - 1e-6:
						back += 1
					last = row._frac
					if pass_i == 0 and rug.wash_state().done == 0 and row._frac > tick + 1e-4:
						_fails.append("passou o tique antes da 1ª lavagem acabar (%.3f)" % row._frac)
						return _end()
		if pass_i == 0:
			var ws: Dictionary = rug.wash_state()
			_check(ws.done == 1, "1ª lavagem completa (%s)" % str(ws))
			row.track(rug, 0.016)
			_check(absf(row._frac - tick) < 1e-4, "a barra para exatamente no tique no fim da 1ª lavagem (%.4f vs %.4f)" % [row._frac, tick])
			for i in 30:  # molhado between passes: it holds on the tick
				row.track(rug, 0.016)
			_check(absf(row._frac - tick) < 1e-4, "entre as lavagens a barra fica no tique (%.4f)" % row._frac)
	_check(back == 0, "a barra nunca anda para trás (%d recuos)" % back)
	_check(row._frac > tick, "a 2ª lavagem faz a barra passar do tique (%.3f)" % row._frac)
	_end()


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


func _grid(rug: Rug) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h := rug.size * 0.5 + Vector2(0.1, 0.1)
	var x := -h.x
	while x <= h.x:
		var z := -h.y
		while z <= h.y:
			out.append(rug.to_global(Vector3(x, 0, z)))
			z += 0.08
		x += 0.08
	return out
