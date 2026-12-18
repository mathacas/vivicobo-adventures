extends SceneTree
## HouseGen (scripts/contracts/house_gen.gd) and the "Casa gerada" level:
##  1. data, 300 seeds: a house comes out, same seed = same house, the rules hold (living room on the
##     front wall, kitchen on the living room, bathroom on a bedroom, kid rooms only with kids);
##  2. physics, SEEDS: the level builds with no error and the robot (0.34 m) reaches every room. Flood
##     fill of robot-sized cylinders on a 5 cm grid from the robot's start (props it pushes ignored).
## Prints "RESULTADO: ok" or "FALHA <what>" lines.
## bash tools/gpc/qa/godot.sh --headless -s res://tools/tests/house_gen_check.gd

const SEEDS := [1, 8, 9, 44, 230, 11, 2024, 9001]  ## the printed ones (planos/prints/casa_gerada_<seed>.png) and earlier troublemakers
const STEP := 0.05
const MIN_REACH := 0.3   ## fraction of a room's floor the robot must reach (the rest is furniture)
const MAX_DEAD_M2 := 0.05  ## free floor the robot cannot reach (a gap behind a piece)

var _fails := PackedStringArray()


func _initialize() -> void:
	_data_rules()
	_spawn_rules()
	for s: int in SEEDS:
		await _reach(s)
	print("RESULTADO: %s" % ("ok" if _fails.is_empty() else "%d falhas" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)


func _data_rules() -> void:
	var empty := 0
	for s in range(1, 301):
		var c := ContractCatalog.generate(s, {"size": "P"})
		var d := HouseGen.build(c)
		if d.is_empty():
			empty += 1
			continue
		if s <= 5:
			_check(str(HouseGen.build(ContractCatalog.generate(s, {"size": "P"}))) == str(d), "seed %d: mesma semente, mesma casa" % s)
		_tall_rule(s, d)
		_household_rules(c, d)
		var plan: Array = d.plan
		var sala: Rect2
		var coz: Rect2
		var bath: Rect2
		var beds: Array = []
		var kid_room := false
		for r: Dictionary in plan:
			match r.kind:
				&"sala": sala = r.rect
				&"cozinha": coz = r.rect
				&"banheiro": bath = r.rect
				&"quarto":
					beds.append(r.rect)
					kid_room = kid_room or r.sub in [&"criancas", &"bebe"]
		_check(absf(sala.end.y - d.house_d * 0.5) < 0.01, "seed %d: sala no muro da frente" % s)
		_check(HouseGen._shared(coz, sala).y >= 1.4, "seed %d: cozinha encosta na sala" % s)
		var near := false
		for b: Rect2 in beds:
			near = near or HouseGen._shared(bath, b).y >= 1.0
		_check(near, "seed %d: banheiro perto de um quarto" % s)
		var has_kids := not (c.rooms.get("kids", []) as Array).is_empty()
		_check(not kid_room or has_kids, "seed %d: quarto de criança só com criança" % s)
		_check(kid_room or not has_kids or beds.size() < 2, "seed %d: criança e 2 quartos = quarto de criança" % s)
		_check(d.house_w <= 8.0 and d.house_d <= 6.0, "seed %d: casa P (%.1f x %.1f)" % [s, d.house_w, d.house_d])
		# the no-dead-gap rule, piece by piece: flush on a wall / a piece, or a robot-wide gap away
		for gr: Dictionary in d.gaps:
			var u: Rect2 = gr.u
			var ps: Array = gr.pieces
			for i in ps.size():
				var a: Rect2 = ps[i]
				var wg := [a.position.x - u.position.x, a.position.y - u.position.y, u.end.x - a.end.x, u.end.y - a.end.y]
				var tucked := false  # a chair tucked under a desk / table leans on it (HouseGen._pieces_ok)
				for j in ps.size():
					tucked = tucked or (j != i and HouseGen._overlaps(a, ps[j]))
				for side in 4:
					if not gr.open[side] and not tucked and wg[side] > -0.01:  # (wall stubs sit outside the usable rect)
						_check(not HouseGen._bad_gap(wg[side], HouseGen.GAP), "seed %d: %s, peça %s a %.2f m da parede" % [s, gr.name, a, wg[side]])
				for j in range(i + 1, ps.size()):
					var g := HouseGen._facing_gap(a, ps[j])
					_check(not HouseGen._bad_gap(g, HouseGen.GAP), "seed %d: %s, fresta de %.2f m entre %s e %s" % [s, gr.name, g, a, ps[j]])
	_check(empty <= 3, "casas que não saíram: %d de 300" % empty)
	# the house and the client apart: one house seed, other clients -> the same plan (rooms, walls, dock)
	for hs in range(1, 21):
		var ref := {}
		for cl in [hs, hs + 500, hs + 1000]:
			var c := ContractCatalog.generate(cl, {"size": "P"})
			c.house_seed = hs
			var d := HouseGen.build(c)
			if d.is_empty():
				_check(false, "casa %d, cliente %d: não mobiliou" % [hs, cl])
				continue
			var shell := str([d.plan.map(func(r: Dictionary) -> Rect2: return r.rect), d.partitions, d.dock_pos, d.house_w, d.house_d])
			if ref.is_empty():
				ref.shell = shell
			else:
				_check(shell == ref.shell, "casa %d: mesma planta com o cliente %d" % [hs, cl])


func _reach(s: int) -> void:
	var lvl: CasaGeradaLevel = load("res://scenes/levels/casa_gerada.tscn").instantiate()
	lvl.house_seed = s
	root.add_child(lvl)
	for i in 6:
		await physics_frame
	var d: Dictionary = lvl.data
	if d.is_empty():
		_check(false, "seed %d: a fase não gerou casa" % s)
		lvl.queue_free()
		return
	_clipping(lvl, s)
	var W: float = d.house_w
	var D: float = d.house_d + d.yard_d
	var lo := Vector2(-W * 0.5, -d.house_d * 0.5)
	var nx := ceili(W / STEP)
	var nz := ceili(D / STEP)
	var space := lvl.get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = Robot.RADIUS + 0.005
	shape.height = 0.08
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.exclude = [lvl.robot.get_rid()]
	var free := PackedByteArray()
	free.resize(nx * nz)
	for j in nz:
		for i in nx:
			q.transform = Transform3D(Basis(), Vector3(lo.x + (i + 0.5) * STEP, 0.055, lo.y + (j + 0.5) * STEP))
			var ok := 1
			for h in space.intersect_shape(q, 8):
				if not (h.collider is RigidBody3D):
					ok = 0
					break
			free[j * nx + i] = ok
	var seen := PackedByteArray()
	seen.resize(nx * nz)
	var rp: Vector3 = lvl.robot.global_position
	var start := clampi(int((rp.z - lo.y) / STEP), 0, nz - 1) * nx + clampi(int((rp.x - lo.x) / STEP), 0, nx - 1)
	_check(free[start] == 1, "seed %d: o robô começa num lugar livre" % s)
	var ray := PhysicsRayQueryParameters3D.create(rp + Vector3(0, 0.5, 0), rp + Vector3(0, -1.0, 0))
	ray.exclude = [lvl.robot.get_rid()]
	_check(not space.intersect_ray(ray).is_empty() and rp.y > -0.1, "seed %d: há chão debaixo do robô (%s)" % [s, rp])
	var queue: Array[int] = [start]
	seen[start] = 1
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		var ki := k % nx
		var kj := k / nx
		for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var a := ki + dd.x
			var b := kj + dd.y
			if a < 0 or b < 0 or a >= nx or b >= nz:
				continue
			var n := b * nx + a
			if seen[n] == 0 and free[n] == 1:
				seen[n] = 1
				queue.append(n)
	# dead pockets: free floor the robot cannot get to (the "no dead gaps" rule)
	# (cells inside a piece's footprint are hollow meshes, not floor: skipped)
	var solids: Array = d.solids
	for k in nx * nz:
		if free[k] == 1 and seen[k] == 0:
			var p := lo + Vector2(k % nx + 0.5, k / nx + 0.5) * STEP
			for sr: Rect2 in solids:
				if sr.grow(0.03).has_point(p):
					seen[k] = 2
					break
	var dead := 0
	for k in nx * nz:
		if free[k] == 1 and seen[k] == 0:
			dead += 1
	var dead_m2 := dead * STEP * STEP
	if OS.get_environment("HG_DEBUG") != "":
		_pockets(free, seen, nx, nz, lo, s)
	_check(dead_m2 <= MAX_DEAD_M2, "seed %d: bolsões sem acesso %.2f m²" % [s, dead_m2])
	var line := "seed %d (%s, %s, %.1fx%.1f):" % [s, d.style, lvl.contract.household, W, d.house_d]
	for r: Dictionary in d.plan:
		var rect: Rect2 = r.rect
		var tot := 0
		var got := 0
		for j in nz:
			for i in nx:
				var p := Vector2(lo.x + (i + 0.5) * STEP, lo.y + (j + 0.5) * STEP)
				if rect.grow(-0.1).has_point(p):
					tot += 1
					got += seen[j * nx + i]
		var f := float(got) / maxf(tot, 1)
		line += " %s %d%%" % [r.name, int(f * 100)]
		_check(f >= MIN_REACH, "seed %d: robô alcança %s (%d%%)" % [s, r.name, int(f * 100)])
	line += " | sem acesso %.2f m²" % dead_m2
	print(line)
	lvl.queue_free()
	await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
		print("FALHA " + what)


## Debug (HG_DEBUG=1): each dead pocket's box and size.
func _pockets(free: PackedByteArray, seen: PackedByteArray, nx: int, nz: int, lo: Vector2, s: int) -> void:
	var done := PackedByteArray()
	done.resize(nx * nz)
	for k0 in nx * nz:
		if free[k0] == 0 or seen[k0] != 0 or done[k0] == 1:
			continue
		var box := Rect2(lo + Vector2(k0 % nx, k0 / nx) * STEP, Vector2.ZERO)
		var q: Array[int] = [k0]
		done[k0] = 1
		var n := 0
		while not q.is_empty():
			var k: int = q.pop_back()
			n += 1
			box = box.expand(lo + Vector2(k % nx, k / nx) * STEP)
			for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var a: int = k % nx + dd.x
				var b: int = k / nx + dd.y
				if a < 0 or b < 0 or a >= nx or b >= nz:
					continue
				var m := b * nx + a
				if free[m] == 1 and seen[m] == 0 and done[m] == 0:
					done[m] = 1
					q.append(m)
		print("  seed %d bolsão %d células em %s" % [s, n, box])


## No mesh crosses a wall (human: furniture ~1 cm+ off wall faces, no z-fighting): every visible mesh of
## the furniture, the Tiny Treats props, the code-built pieces and the dock against every wall mesh (group
## `wall`: WallOcclusion's bodies, lintels, skirting, sills). Walls against walls: no two meshes of different
## segments overlap (a cap shares its own body's box: same `wall_segment`, skipped).
func _clipping(lvl: Node3D, s: int) -> void:
	var walls: Array = []  # [AABB, segment id]
	var others: Array = []
	for m: MeshInstance3D in lvl.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.mesh == null or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var a: AABB = m.global_transform * m.get_aabb()
		if m.is_in_group(&"wall"):
			walls.append([a, int(m.get_meta(&"wall_segment", -1))])
			continue
		var top: Node = m
		while top.get_parent() != lvl and top.get_parent() != null and String(top.get_parent().name) != "TinyTreats":
			top = top.get_parent()
		var tn := String(top.name)
		if tn == "Entrada":
			continue  # the entry door (casa_gerada _entry_door): part of its wall, flush on the inner face
		if m.mesh is BoxMesh and top.get_parent() == lvl and not tn.begins_with("Furniture"):
			var sz: Vector3 = (m.mesh as BoxMesh).size
			if minf(minf(sz.x, sz.y), sz.z) < 0.05:
				continue  # door frames, trims
		if a.size.y < 0.005 or a.position.y > 2.4 or a.size.x > 3.0 or a.size.z > 3.0:
			continue
		var label := tn + "/" + String(m.name)
		if top.has_meta(&"id"):
			label = String(top.get_meta(&"id")) + "/" + String(m.name)
		elif m.get_parent() != top:
			label = tn + "/" + String(m.get_parent().name) + "/" + String(m.name)
		others.append([a, label + " %s" % snapped(a.size, Vector3(0.01, 0.01, 0.01))])
	for o: Array in others:
		for w: Array in walls:
			var i: AABB = (o[0] as AABB).intersection(w[0])
			if i.size.x > 0.001 and i.size.y > 0.001 and i.size.z > 0.001:
				_check(false, "seed %d: %s entra %.3f m numa parede em %s" % [s, o[1], minf(i.size.x, i.size.z), snapped(i.get_center(), Vector3(0.01, 0.01, 0.01))])
	var overlaps := 0
	for i in walls.size():
		for j in range(i + 1, walls.size()):
			if walls[i][1] >= 0 and walls[i][1] == walls[j][1]:
				continue
			var x: AABB = (walls[i][0] as AABB).intersection(walls[j][0])
			if x.size.x > 0.002 and x.size.y > 0.002 and x.size.z > 0.002:
				overlaps += 1
	_check(overlaps == 0, "seed %d: %d sobreposições entre paredes" % [s, overlaps])


## The robot never starts off the floor (human: fell into the void right after taking a contract): over the
## contracts the board deals (every size, every twist), the start and the dock stand inside a room's floor,
## a robot radius off its edge, and the floor reaches under them.
func _spawn_rules() -> void:
	var n := 0
	for s in range(1, 401):
		var c := ContractCatalog.generate(s * 13 + 7)  # the board's sizes and modifiers, not only "P"
		var d := HouseGen.build(c)
		if d.is_empty():
			continue
		n += 1
		_household_rules(c, d)
		if (c.tasks as Array).any(func(tk: Dictionary) -> bool: return tk.get("id", &"") == &"extra_cortador"):
			_check(d.grass, "contrato %d: bônus de aparar a grama numa casa sem grama" % c.seed)
		var W: float = d.house_w
		var outline := Rect2(-W * 0.5, -d.house_d * 0.5, W, d.house_d + d.yard_d)
		for k: String in ["start", "dock_pos"]:
			var p: Vector3 = d[k]
			var q := Vector2(p.x, p.z)
			var inside := false
			for row: Array in d.rooms:
				if (row[2] as Rect2).grow(-0.15).has_point(q):
					inside = true
			_check(inside and outline.grow(-0.15).has_point(q) and absf(p.y) < 0.01, "contrato %d: %s fora do piso em %s" % [c.seed, k, p])
	_check(n >= 380, "contratos do quadro que geraram casa: %d de 400" % n)


## Tall pieces (h >= HouseGen.TALL_H: fridge, bunk bed, bookcase, wardrobe) stand flush on the house's back or
## left outer wall (human: a tall block in mid-house hid the rooms), within 0.1 m of it.
func _tall_rule(s: int, d: Dictionary) -> void:
	var items: Array = []
	for f: Dictionary in d.furniture:
		items.append(["furn:" + String(f.id), f.pos, f.yaw])
	for b: Dictionary in d.boxes:
		items.append(["box:" + String(b.id), b.pos, b.yaw])
	for p: Array in d.props:
		items.append([p[0], p[1], p[2]])
	for it: Array in items:
		var pc: Dictionary = HouseGen.PIECES.get(it[0], {})
		if float(pc.get("h", 0.0)) < HouseGen.TALL_H:
			continue
		var rr := HouseGen._rot_rect(HouseGen._r(pc.r), float(it[2]))
		var pos: Vector3 = it[1]
		rr.position += Vector2(pos.x, pos.z)
		var near: bool = rr.position.x - (-float(d.house_w) * 0.5) <= 0.1 or rr.position.y - (-float(d.house_d) * 0.5) <= 0.1
		_check(near, "seed %d: %s alto longe das paredes de trás/esquerda (%s)" % [s, it[0], rr])


## Hard furnishing rules (human, playtest: a bathroom with no shower): a bathroom with a shower or a bath, a
## toilet and a sink; a kitchen with a fridge, a sink and a stove; beds for the household (a couple: a double
## bed; each child a bed, a baby a crib; every bedroom but the office a bed). A moving-out house keeps only
## the fixed pieces (no beds).
const COUPLES := [&"casal", &"familia", &"familia_bebe", &"familia_pet", &"avos"]
func _household_rules(c: Dictionary, d: Dictionary) -> void:
	var tag := "contrato %d (%s, %s)" % [c.seed, c.household, c.type]
	var ids := {}
	for p: Array in d.props:
		ids[p[0]] = ids.get(p[0], 0) + 1
	for f: Dictionary in d.furniture:
		ids["furn:" + String(f.id)] = ids.get("furn:" + String(f.id), 0) + 1
	for b: Dictionary in d.boxes:
		ids["box:" + String(b.id)] = ids.get("box:" + String(b.id), 0) + 1
	_check(ids.has("bathroom/shower") or ids.has("bathroom/bath"), "%s: banheiro sem chuveiro nem banheira" % tag)
	_check(ids.has("bathroom/toilet") and ids.has("bathroom/cabinet_bathroom"), "%s: banheiro sem vaso ou pia" % tag)
	for ap: Dictionary in d.get("appliances", []):
		ids["eletro:" + String(ap.id)] = 1
	var fridge: bool = ids.has("kitchen/fridge") or ids.has("eletro:frigobar_retro") or ids.has("eletro:frigobar_cubo")
	var stove: bool = ids.has("kitchen/stove") or ids.has("eletro:fogao_2bocas_forno") or ids.has("eletro:fogao_2bocas_mesa")
	_check(fridge and ids.has("kitchen/countertop_sink") and stove, "%s: cozinha sem geladeira, pia ou fogão" % tag)
	if c.get("furniture", "full") == "fixed":
		return
	var doubles: int = ids.get("furn:cama_casal", 0)
	var singles: int = ids.get("furn:cama_solteiro", 0) + 2 * int(ids.get("furn:beliche", 0))
	var cribs: int = ids.get("box:berco", 0)
	_check(doubles + singles + cribs > 0, "%s: casa sem cama" % tag)
	var couple: bool = c.household in COUPLES
	if couple:
		_check(doubles >= 1, "%s: casal sem cama de casal" % tag)
	var kids: Array = c.rooms.get("kids", [])
	var babies := kids.filter(func(k: Dictionary) -> bool: return int(k.age) <= 2).size()
	var older := kids.size() - babies
	_check(cribs >= babies, "%s: %d bebê(s), %d berço(s)" % [tag, babies, cribs])
	_check(singles + 2 * maxi(0, doubles - (1 if couple else 0)) >= older, "%s: %d criança(s), camas para %d" % [tag, older, singles + 2 * maxi(0, doubles - (1 if couple else 0))])
	for room: Dictionary in d.plan:
		if room.kind != &"quarto" or room.sub == &"escritorio":
			continue
		var rr: Rect2 = room.rect
		var has_bed := false
		for f: Dictionary in d.furniture:
			if String(f.id) in ["cama_casal", "cama_solteiro", "beliche"] and rr.has_point(Vector2(f.pos.x, f.pos.z)):
				has_bed = true
		for b: Dictionary in d.boxes:
			if b.id == "berco" and rr.has_point(Vector2(b.pos.x, b.pos.z)):
				has_bed = true
		_check(has_bed, "%s: %s sem cama" % [tag, room.name])
