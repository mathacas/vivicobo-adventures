extends SceneTree
## Wax + polish progress: smeared shine laid on bare floor first (the case that left "falta polir"),
## then the whole floor waxed and polished. HUD bar, completion and the radar's per-texel predicate
## (FloorPatch.texel_needs_polish) must agree. Prints "RESULTADO: ok" or "FALHA <what>".

var _fails := PackedStringArray()


func _initialize() -> void:
	var room: TestRoom = load("res://scenes/levels/test_room.tscn").instantiate()
	root.add_child(room)
	await process_frame
	for i in 40:
		await process_frame
	var patch: FloorPatch = null
	for p: FloorPatch in get_nodes_in_group("floor_patch"):
		if p.waxable:
			print("PATCH ", p.name, " total ", p._wax_total, " size ", p.size)
	for p: FloorPatch in get_nodes_in_group("floor_patch"):
		if p.waxable and p._wax_total > 4000.0:  # a floor with real reachable wax area
			patch = p
			break
	_check(patch != null, "existe um piso encerável")
	if patch == null:
		_end()
		return
	patch._complete()  # clean: wax is only allowed after that
	await process_frame
	var o := patch.global_position
	var half := patch.size * 0.5
	var rad := 0.2
	# 1) the robot carries wax over bare floor: shine smeared where nothing is waxed yet
	for i in 12:
		patch.smear_polish(o + Vector3(-half.x + 0.3 + i * 0.1, 0, -0.3), rad, 1.0)
	# 2) wax the whole floor in a lawnmower sweep, 3) polish it the same way
	for pol: bool in [false, true]:
		var z := -half.y + 0.05
		while z < half.y:
			var x := -half.x + 0.05
			while x < half.x:
				if pol:
					patch.polish(o + Vector3(x, 0, z), rad)
				else:
					patch.wax(o + Vector3(x, 0, z), rad, 1.0)
				x += 0.08
			z += 0.08
		if not pol:
			_check(patch.wax_fraction() == 1.0, "encerar tudo -> Encerar 100%% (%.3f)" % patch.wax_fraction())
			_check(patch.polish_fraction() < 0.5, "encerar nao conta como polir (%.3f)" % patch.polish_fraction())
			# the smeared strip, now waxed over, is polished: the HUD count must include it (it did not before)
			var pc := 0
			for yy in patch._wax_img.get_height():
				for xx in patch._wax_img.get_width():
					if (patch._wax_skip.is_empty() or patch._wax_skip[yy * patch._wax_img.get_width() + xx] == 0) and FloorPatch.texel_polished(patch._wax_img.get_pixel(xx, yy).r, patch._wax_img.get_pixel(xx, yy).g):
						pc += 1
			_check(pc > 0 and patch._pol_cov == pc, "polido pelo carrinho de cera conta no HUD (%d vs %d)" % [patch._pol_cov, pc])
	# the radar's view: texels waxed but not polished, among the reachable ones
	var left := 0
	var polished := 0
	var w := patch._wax_img.get_width()
	for y in patch._wax_img.get_height():
		for x in w:
			if patch._wax_skip.is_empty() or patch._wax_skip[y * w + x] == 0:
				var px := patch._wax_img.get_pixel(x, y)
				if FloorPatch.texel_polished(px.r, px.g):
					polished += 1
				if FloorPatch.texel_needs_polish(px.r, px.g):
					left += 1
	print("texels que precisam de polimento: ", left, " | barra de polir: ", patch.polish_fraction(), " | waxed: ", patch.waxed)
	print("DBG pol_cov ", patch._pol_cov, " brute polished ", polished, " total ", patch._wax_total, " wax_cov ", patch._wax_cov, " size ", patch.size)
	_check(patch.waxed or patch.polish_fraction() > 0.97, "o HUD/conclusão diz que acabou (%.3f)" % patch.polish_fraction())
	_check(patch.polish_fraction() == 1.0, "polir tudo -> Polir 100%% (%.3f)" % patch.polish_fraction())
	_check(patch.wax_fraction() == 1.0, "polido continua contando como encerado (%.3f)" % patch.wax_fraction())
	_check(patch._pol_cov == polished or patch.waxed, "a contagem do HUD bate com os texels (%d vs %d)" % [patch._pol_cov, polished])
	_check(left <= maxi(4, int(patch._wax_total * 0.003)), "o radar não vê mais nada para polir (%d)" % left)
	_end()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _end() -> void:
	if _fails.is_empty():
		print("RESULTADO: ok")
	else:
		for f in _fails:
			print("FALHA ", f)
	quit()
