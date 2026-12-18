class_name HouseGen
extends RefCounted
## Houses built by rules for the Serviços mode (planos/casas_procedurais.md): a ContractCatalog contract
## in, HouseLevel data out (rooms / partitions / props / rugs / stuck spots / puddles / dock), read by
## CasaGeradaLevel (scripts/level/casa_gerada.gd). Pure data, no nodes. Same contract seed = same house.
##
##   HouseGen.build(ContractCatalog.generate(seed, {"size": "P"})) -> Dictionary
##
## Plan (size P, ~6 x 5 m): two bands of rooms on a 0.5 m grid. The front band (+Z, by the camera)
## holds the living room with the front door (and the dock); the back band (-Z, the tall wall with the
## windows) and the rest of the front band hold kitchen, bathroom and bedrooms. Rules, checked on every
## try (a failed try draws again, up to TRIES):
##   - the living room is in the front band, the front door in its wall;
##   - the kitchen shares a wall with the living room, or opens into it ("americana", no wall);
##   - the bathroom shares a wall with a bedroom;
##   - every room has a 0.9 m door to the living room, or to a room that has one (never through the
##     bathroom); a bathroom with no wall on the living room is a suite;
##   - every room's furniture fits (recipes below).
## Furnishing: each room kind has 3-6 recipes (one drawn). Placement rule (human, "no dead gaps"): a
## piece stands flush on a wall / another piece, or a robot-wide gap (GAP) away; nothing in front of a
## door (a keep-out zone each side of it). Dirt comes from the contract's tags (dirt story).
## Coordinates: the house is centred on the origin, x -w/2..w/2, z -d/2..d/2; the yard runs on from
## z = d/2. Rect2 here is (x, z).

const TRIES := 300
const DOOR_W := 0.9
const ENTRY_W := 0.8          ## the closed entry door on an outer wall (plan.entry)
const DOOR_MARGIN := 0.7      ## door centre this far from the ends of the wall it is in
const DOOR_KEEP := 0.7        ## keep-out depth each side of a door
const GAP := 0.4              ## robot-wide gap (the robot is 0.34 m; the rule says >= 0.36, a bit more to turn in)
const RUG_GAP := 0.45         ## rugs: the edge blocks a robot without the hop module
const FLUSH := 0.006          ## closer than this = touching
const WALL_CLEAR := 0.045     ## furniture off every wall face (skirting +1.5 cm, window sills +3.5 cm): no z-fighting
const PART := 0.06            ## half a partition (they are centred on their line)
const YARD_D := 1.5
const DOCK_OUT := 0.45        ## dock pad centre this far off its wall (pad r 0.27: a visible strip of floor behind it)
const DOCK_CLEAR := 0.35      ## clear radius round the dock pad (DockPad.REACH)
const FURN_S := 0.8           ## Blender furniture at 80% (like Fase 1 and the Kitnet)
const PROP_SCALE := 0.8       ## Tiny Treats at TT_SCALE x this = 0.4

## Footprints at the level's scale, at yaw 0: [x0, z0, x1, z1]. Their "back" (the side that goes on a
## wall) is local -Z for Tiny Treats and beds, -X for sofas, +X for the TV rack (groups turn them so
## every group's back is -Z). "h": height (tall pieces keep off the windows).
const PIECES := {
	"kitchen/fridge": {"r": [-0.4, -0.2, 0.42, 0.45], "h": 1.2},  # doors included (separate nodes)
	"kitchen/countertop_sink": {"r": [-0.4, -0.3, 0.4, 0.3], "h": 0.4},
	"kitchen/stove": {"r": [-0.4, -0.3, 0.4, 0.36], "h": 0.4},
	# compact kitchen pieces (assets/models/furniture/*.glb in Tiny Treats units: built by the level at the
	# kitchen prop scale, CasaGeradaLevel._appliance; back -Z like the Tiny Treats run)
	"eletro:frigobar_retro": {"r": [-0.2, -0.19, 0.2, 0.19], "h": 0.5},
	"eletro:frigobar_cubo": {"r": [-0.195, -0.19, 0.195, 0.19], "h": 0.5},
	"eletro:fogao_2bocas_forno": {"r": [-0.225, -0.3, 0.225, 0.36], "h": 0.52},
	"kitchen/countertop_straight_A": {"r": [-0.4, -0.3, 0.4, 0.3], "h": 0.4},
	"kitchen/countertop_single": {"r": [-0.2, -0.3, 0.2, 0.3], "h": 0.4},
	"kitchen/table_A": {"r": [-0.4, -0.3, 0.4, 0.3], "h": 0.4},
	"kitchen/table_C": {"r": [-0.3, -0.3, 0.3, 0.3], "h": 0.4},
	"kitchen/chair": {"r": [-0.16, -0.207, 0.16, 0.16], "h": 0.49},
	"bathroom/bath": {"r": [-0.4, -0.6, 0.4, 0.6], "h": 0.64},
	"bathroom/shower": {"r": [-0.23, -0.04, 0.23, 0.43], "h": 0.8},
	"bathroom/toilet": {"r": [-0.2, -0.045, 0.2, 0.48], "h": 0.47},
	"bathroom/cabinet_bathroom": {"r": [-0.3, -0.195, 0.3, 0.27], "h": 0.6, "s": 0.75},
	"bathroom/plant": {"r": [-0.165, -0.165, 0.165, 0.165], "h": 0.26},
	"bathroom/bin": {"r": [-0.11, -0.11, 0.11, 0.11], "h": 0.2},
	"furn:sofa_1": {"r": [-0.26, -0.39, 0.26, 0.39], "h": 0.42},
	"furn:sofa_2": {"r": [-0.26, -0.64, 0.26, 0.64], "h": 0.42},
	"furn:sofa_3": {"r": [-0.26, -0.89, 0.26, 0.89], "h": 0.42},
	"furn:sofa_l": {"r": [-0.276, -0.89, 0.74, 0.89], "h": 0.42},
	"furn:cama_solteiro": {"r": [-0.32, -0.62, 0.32, 0.62], "h": 0.54},
	"furn:cama_casal": {"r": [-0.52, -0.62, 0.52, 0.62], "h": 0.54},
	"furn:beliche": {"r": [-0.32, -0.62, 0.35, 0.62], "h": 0.93},
	"furn:criado": {"r": [-0.16, -0.152, 0.16, 0.172], "h": 0.29},
	"furn:rack": {"r": [-0.17, -0.4, 0.15, 0.4], "h": 0.75},
	# the racks by shape (blender-robo, 18/12; the TV is its own model on top, TV_MOUNT): back at +X
	"furn:rack_portas_puxador": {"r": [-0.17, -0.4, 0.15, 0.4], "h": 0.75},
	"furn:rack_portas_correr": {"r": [-0.17, -0.4, 0.15, 0.4], "h": 0.75},
	"furn:rack_baixo": {"r": [-0.17, -0.4, 0.15, 0.4], "h": 0.63},
	"furn:rack_estreito": {"r": [-0.17, -0.28, 0.15, 0.28], "h": 0.82},
	"furn:caixa_p": {"r": [-0.18, -0.164, 0.18, 0.164], "h": 0.24},
	"furn:caixa_m": {"r": [-0.168, -0.172, 0.168, 0.172], "h": 0.24},
	"furn:caixa_g": {"r": [-0.24, -0.244, 0.24, 0.244], "h": 0.34},
	# built in code by the level (blocks): coffee table on legs, pouf, toy block, the chest the ramp climbs
	"box:mesinha": {"r": [-0.35, -0.22, 0.35, 0.22], "h": 0.2},
	"box:puff": {"r": [-0.18, -0.18, 0.18, 0.18], "h": 0.22},
	"box:brinquedo": {"r": [-0.2, -0.15, 0.2, 0.15], "h": 0.3},
	"box:bau": {"r": [-0.4, -0.275, 0.4, 0.275], "h": 0.14},
	"box:rampa": {"r": [-0.3, -0.225, 0.3, 0.225], "h": 0.14},
	"box:acesso": {"r": [-0.25, -0.225, 0.25, 0.225], "h": 0.0},  # free floor at the ramp's foot (nothing is built)
	"box:caminha": {"r": [-0.25, -0.2, 0.25, 0.2], "h": 0.1},  # the pet's bed (PetMess hotspot)
	"box:berco": {"r": [-0.4, -0.24, 0.4, 0.24], "h": 0.45},  # crib (a blockout: no model yet)
	"box:escrivaninha": {"r": [-0.4, -0.22, 0.4, 0.22], "h": 0.38},  # desk (blockout)
	# more blockouts (no model yet; the level builds a labelled box, CasaGeradaLevel.BLOCKOUT_NAMES)
	"box:banqueta": {"r": [-0.15, -0.15, 0.15, 0.15], "h": 0.45},  # island stool
	"box:mesa_lateral": {"r": [-0.18, -0.18, 0.18, 0.18], "h": 0.4},  # side table by the sofa
	"box:estante": {"r": [-0.4, -0.15, 0.4, 0.15], "h": 1.2},  # bookcase (tall: back walls only)
	"box:guarda_roupa": {"r": [-0.5, -0.28, 0.5, 0.28], "h": 1.6},  # wardrobe (tall: back walls only)
}

## Width ranges (m, along the band) per room kind.
const WIDTH := {&"sala": [3.0, 4.5], &"cozinha": [2.5, 3.5], &"banheiro": [1.5, 1.5], &"quarto": [2.5, 3.5]}  # small bathroom, roomy kitchen (human)
## Size tiers (human: "casas extremamente pequenas, pequenas normais, médias, grandes"). Per tier: the back
## band's width range, the band depths, the bedrooms (and the chance of the second), the chance of an open
## kitchen, and the room widths (on the 0.5 grid). micro = a kitnet: one small bedroom, an open kitchenette.
## enorme (human, 18/12): bigger than G, two more bedrooms, a big sala, two bathrooms, a deeper yard.
const TIERS := {
	"micro": {"bw": [4.0, 6.5], "depth": [2.5, 2.5], "beds": [1, 1], "beds_p": 0.0, "open": 1.0, "front_p": 0.6, "front_max": 2,
		"width": {&"sala": [2.0, 4.0], &"cozinha": [2.0, 2.5], &"banheiro": [2.0, 2.0], &"quarto": [2.5, 2.5]}},
	"pequena": {"bw": [5.5, 8.0], "depth": [2.5, 3.0], "beds": [1, 2], "beds_p": 0.65, "open": 0.35, "width": WIDTH},
	"media": {"bw": [7.5, 10.5], "depth": [3.0, 3.5], "beds": [2, 3], "beds_p": 0.5, "open": 0.35,
		"width": {&"sala": [3.5, 5.0], &"cozinha": [3.0, 3.5], &"banheiro": [1.5, 2.0], &"quarto": [2.5, 3.5]}},
	"grande": {"bw": [10.0, 15.0], "depth": [3.5, 4.0], "beds": [3, 4], "beds_p": 0.4, "open": 0.35, "front_p": 0.4, "front_max": 3,
		"width": {&"sala": [4.5, 6.0], &"cozinha": [3.0, 4.0], &"banheiro": [2.0, 2.0], &"quarto": [3.0, 4.0]}},
	"enorme": {"bw": [15.0, 21.0], "depth": [4.0, 4.5], "beds": [5, 6], "beds_p": 0.5, "open": 0.35, "front_p": 0.45, "front_max": 5, "baths": 2, "yard": 3.0,
		"width": {&"sala": [6.0, 8.0], &"cozinha": [3.5, 4.5], &"banheiro": [2.0, 2.5], &"quarto": [3.0, 4.0]}},
}

## Dirt tags -> what the house gets (see _dirt).
const CAKED_TAGS := [&"lama", &"pegadas", &"po_grosso", &"teia", &"papinha"]

static var _rng := RandomNumberGenerator.new()


const FURNISH_TRIES := 8      ## whole-house furnish attempts (the persian rug, the ramp)
const ROOM_TRIES := 12        ## retries of one room's recipe (its own stream)


## The level data for a contract (ContractCatalog.generate). Size P only for now (M / G build a P).
## The HOUSE and the CLIENT are apart (human): the house seed (c.house_seed, else c.seed) gives the plan
## alone (size, rooms, walls, doors, dock); the client (the contract: household, style, job, dirt, and its
## history c.events) only gives the rooms their roles, furnishes and dirties that plan, never moves a wall.
## Random streams: plan (house seed) / furniture (house, client, room, its re-rolls) / dirt / variants.
static func build(c: Dictionary) -> Dictionary:
	var hs := int(c.get("house_seed", c.get("seed", 0)))
	var cs := int(c.get("seed", 0))
	var cl := apply_events(c)
	if cl.get("type", &"") == &"colecao_tapetes" and not (cl.get("rugs", []) as Array).is_empty():
		return _workshop(cl)  # the rug collector: a washing workshop, not a house
	# the house seed's own plan first; a family it cannot hold (a bed for each child, a crib for the
	# baby: hard rules) moves to a neighbouring house (human: furniture matches the household)
	var tier := _tier(cl)
	for k in HOUSE_SWAPS * 2:
		if k == HOUSE_SWAPS:
			if not tier in ["micro", "enorme"]:
				break
			tier = "pequena" if tier == "micro" else "grande"  # no kitnet (or huge plan) holds this one: the next size
		var kk := k % HOUSE_SWAPS
		var seed_k := hs if kk == 0 else hash([hs, "outra casa", kk])
		var out := _build_in(cl, seed_k, cs, tier)
		if not out.is_empty():
			if k > 0:
				push_warning("HouseGen: house %d too small for client %d, built house %d" % [hs, cs, seed_k])
			return out
	push_warning("HouseGen: house %d could not be furnished for client %d" % [hs, cs])
	return {}


const HOUSE_SWAPS := 4  ## other houses tried when the house seed's own cannot hold the family


static func _build_in(cl: Dictionary, hs: int, cs: int, tier: String) -> Dictionary:
	var base := plan_for(hs, tier)
	if base.is_empty():
		push_warning("HouseGen: no plan after %d tries (house seed %d)" % [TRIES, hs])
		return {}
	for attempt in FURNISH_TRIES:
		var plan: Dictionary = base.duplicate(true)
		plan.house_seed = hs
		plan.client_seed = cs
		plan.attempt = attempt
		_assign_rooms(cl, plan)
		if not _furnish(cl, plan):
			continue
		_rng.seed = hash([hs, cs, attempt, "sujeira"])
		_dirt(cl, plan)
		return _to_level(cl, plan)
	return {}


## The plan of a house seed and size tier: always the same for the same pair, whoever lives there.
static func plan_for(house_seed: int, tier := "pequena") -> Dictionary:
	var tt: Dictionary = TIERS[tier]
	_rng.seed = hash([house_seed, "casa"]) if tier == "pequena" else hash([house_seed, "casa", tier])
	for t in TRIES:
		var beds: int = tt.beds[0]
		if int(tt.beds[1]) > beds and _rng.randf() < float(tt.beds_p):
			beds += 1
		var specs: Array = [{"kind": &"sala", "sub": &"", "name": "Sala"}, {"kind": &"cozinha", "sub": &"", "name": "Cozinha"},
			{"kind": &"banheiro", "sub": &"", "name": "Banheiro"}, {"kind": &"quarto", "sub": &"", "name": "Quarto"}]
		for i in range(2, beds + 1):
			specs.append({"kind": &"quarto", "sub": &"", "name": "Quarto %d" % i})
		if int(tt.get("baths", 1)) > 1:
			specs.append({"kind": &"banheiro", "sub": &"", "name": "Banheiro 2"})
		var plan := _try_plan(specs, _rng.randf() < float(tt.open), tier)
		if plan.is_empty():
			continue
		for r: Dictionary in plan.rooms:
			_wall_stubs(plan, r)
		if not _dock(plan):
			if OS.get_environment("HG_DEBUG") == "1":
				print("HGP dock entry=", not plan.get("entry", {}).is_empty())
			continue
		# a plan is kept only if its fixed rooms can be furnished: a trial with the house seed's own client
		# (the bedrooms flex for any client; the plan's random stream is left where it was)
		var trial: Dictionary = plan.duplicate(true)
		trial.house_seed = house_seed
		trial.client_seed = house_seed
		trial.attempt = 0
		var tc := apply_events(ContractCatalog.generate(house_seed, {"size": {"media": "M", "grande": "G", "enorme": "G"}.get(tier, "P")}))
		if tier == "micro":  # a kitnet is for one person
			tc.household = &"solteiro"
			tc.rooms.kids = []
		_assign_rooms(tc, trial)
		var state := _rng.state
		var furnished := _furnish(tc, trial)
		_rng.seed = hash([house_seed, "casa"])
		_rng.state = state
		if not furnished:
			if OS.get_environment("HG_DEBUG") == "1":
				print("HGP furnish entry_room=", plan.entry.get("room", ""))
			continue
		return plan
	return {}


# --- the client ----------------------------------------------------------------------------------

## The client's history (human: the same family calls again and the house changed with their life).
## c.events = [{kind, ...}] applied in order to a copy of the contract:
##   {"kind": "bebe"}                         a baby arrives (a crib: the office or guest room becomes the baby's)
##   {"kind": "pet", "pet": &"cachorro"}      a pet adopted (its bed, hair, paw prints)
##   {"kind": "cresceu"}                      the kids grew up (+3 years: a crib becomes a bed)
##   {"kind": "festa"}                        a party (crumbs, snacks, wine on the floor)
##   {"kind": "papel", "room": 1, "sub": &"escritorio"}  a bedroom changes role (0 = the main one)
##   {"kind": "refazer", "room": &"sala"}     that room's furniture re-rolled (a new layout, same walls)
static func apply_events(c: Dictionary) -> Dictionary:
	var out := c.duplicate(true)
	if not out.has("rooms"):
		out.rooms = {}
	out.rolls = out.get("rolls", {})
	out.roles = out.get("roles", {})
	var er := RandomNumberGenerator.new()
	er.seed = hash([int(c.get("seed", 0)), "eventos"])
	for e: Dictionary in c.get("events", []):
		match StringName(e.get("kind", "")):
			&"bebe":
				var kids: Array = out.rooms.get("kids", [])
				kids.append({"age": 0, "gender": [&"menino", &"menina"][er.randi() % 2]})
				out.rooms.kids = kids
			&"pet":
				out.rooms.pet = e.get("pet", &"cachorro")
				for t: StringName in [&"pelo", &"pegadas"]:
					if not t in out.get("dirt", []):
						out.dirt = out.get("dirt", []) + [t]
			&"cresceu":
				for k: Dictionary in out.rooms.get("kids", []):
					k.age = int(k.age) + 3
			&"festa":
				for t: StringName in [&"migalhas", &"salgadinho", &"vinho"]:
					if not t in out.get("dirt", []):
						out.dirt = out.get("dirt", []) + [t]
			&"papel":
				out.roles[int(e.get("room", 1))] = StringName(e.get("sub", &"escritorio"))
			&"refazer":
				var k := String(e.get("room", "sala"))
				out.rolls[k] = int(out.rolls.get(k, 0)) + 1
	return out


## The bedrooms' roles for this client (flexible recipe, human): the largest is the main one (couple or
## single); the second is the kids' room (one bed, two beds / bunk, or split by colour), the baby's room
## (crib), a guest room or an office. Babies get a crib in the kids' room if it has the space, else in the
## parents' room. A one-bedroom house with kids: their beds and cribs go in the parents' room where they fit.
static func _assign_rooms(c: Dictionary, plan: Dictionary) -> void:
	var quartos: Array = plan.rooms.filter(func(q: Dictionary) -> bool: return q.kind == &"quarto")
	quartos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rect.get_area() > b.rect.get_area())
	var hh: StringName = c.get("household", &"casal")
	var kids: Array = c.get("rooms", {}).get("kids", [])
	var babies: Array = kids.filter(func(k: Dictionary) -> bool: return int(k.age) <= 2)
	var older: Array = kids.filter(func(k: Dictionary) -> bool: return int(k.age) > 2)
	var cr := RandomNumberGenerator.new()
	cr.seed = hash([int(c.get("seed", 0)), "papeis"])
	for q: Dictionary in quartos:
		q.kids = []
		q.cribs = 0
		q.extra_beds = 0
	var main: Dictionary = quartos[0]
	main.sub = &"solteiro" if hh in [&"solteiro", &"estudantes"] else &"casal"
	main.name = "Quarto"
	for i in quartos.size():
		quartos[i].key = "quarto%d" % i
	if quartos.size() >= 2:
		var k: Dictionary = quartos[1]
		if not older.is_empty():
			k.sub = &"criancas"
			k.kids = older
			k.name = "Quarto das crianças" if older.size() > 1 else "Quarto da criança"
			# a crib too, if the room has the space (one kid and a roomy room), else with the parents
			if k.rect.get_area() >= 7.5 and older.size() == 1:
				k.cribs = babies.size()
			else:
				main.cribs = babies.size()
		elif not babies.is_empty():
			k.sub = &"bebe"
			k.kids = babies
			k.cribs = babies.size()
			k.name = "Quarto do bebê"
		elif hh == &"estudantes":
			k.sub = &"solteiro"
			k.name = "Quarto 2"
		else:
			k.sub = &"hospedes" if cr.randf() < 0.5 else &"escritorio"
		var role: StringName = c.get("roles", {}).get(1, &"")
		if role != &"" and k.kids.is_empty():
			k.sub = role
		if k.sub == &"hospedes":
			k.name = "Quarto de hóspedes"
		elif k.sub == &"escritorio":
			k.name = "Escritório"
	else:
		main.cribs = babies.size()
		main.extra_beds = older.size()
		main.kids = older
	# the bigger tiers' extra bedrooms (media, grande): a student each, else a guest room or an office
	for i in range(2, quartos.size()):
		var q: Dictionary = quartos[i]
		if hh == &"estudantes":
			q.sub = &"solteiro"
			q.name = "Quarto %d" % (i + 1)
		else:
			q.sub = &"escritorio" if cr.randf() < 0.5 else &"hospedes"
			q.name = "Escritório" if q.sub == &"escritorio" else "Quarto de hóspedes"
	var seen := {}  # room names stay unique (the entry, the reports and the labels find rooms by name)
	for q: Dictionary in quartos:
		var nm: String = q.name
		var k2 := 2
		while seen.has(nm):
			nm = "%s %d" % [q.name, k2]
			k2 += 1
		seen[nm] = true
		q.name = nm


## A room's own furniture stream: house, client, the room, its re-rolls (events) and the furnish attempt.
static func _room_seed(plan: Dictionary, c: Dictionary, key: String) -> int:
	return hash([plan.house_seed, plan.client_seed, key, int(c.get("rolls", {}).get(key, 0)), plan.attempt])


# --- rooms ---------------------------------------------------------------------------------------

## One try at the plan: bands, widths, rects, rules, doors. {} when a rule fails.
static func _try_plan(specs: Array, open_k: bool, tier := "pequena") -> Dictionary:
	var tt: Dictionary = TIERS[tier]
	var front: Array = []
	var back: Array = []
	for s: Dictionary in specs:
		if s.kind == &"sala":
			front.append(s)
		elif _rng.randf() < float(tt.get("front_p", 0.3 if s.kind == &"cozinha" and not open_k else 0.25)):
			front.append(s)
		else:
			back.append(s)
	if back.is_empty() or front.size() > int(tt.get("front_max", 2)):
		return {}
	front = _shuffled(front)
	back = _shuffled(back)
	if _rng.randf() < 0.5 and front.size() == 2:
		front.reverse()
	# widths on the 0.5 grid
	var wb := 0.0
	var widths := {}
	for s: Dictionary in back:
		var w := _width(s, tier)
		widths[s.name] = w
		wb += w
	if wb < float(tt.bw[0]) or wb > float(tt.bw[1]):
		return {}
	var wf := 0.0
	for s: Dictionary in front:
		if s.kind != &"sala":
			var w := _width(s, tier)
			widths[s.name] = w
			wf += w
	var ws := wb - wf
	if ws < float(tt.width[&"sala"][0]) or ws > float(tt.width[&"sala"][1]) + 0.5:
		return {}
	widths["Sala"] = ws
	var db: float = tt.depth[_rng.randi() % 2]
	var df: float = tt.depth[_rng.randi() % 2]
	var W := wb
	var D: float = db + df
	var rooms: Array = []
	var x := -W * 0.5
	for s: Dictionary in back:
		rooms.append(_room(s, Rect2(x, -D * 0.5, widths[s.name], db), 0))
		x += widths[s.name]
	x = -W * 0.5
	for s: Dictionary in front:
		rooms.append(_room(s, Rect2(x, -D * 0.5 + db, widths[s.name], df), 1))
		x += widths[s.name]
	var plan := {"w": W, "d": D, "rooms": rooms, "open_k": open_k, "tier": tier}
	var sala := _find(plan, &"sala")
	var cozinha := _find(plan, &"cozinha")
	var banho := _find(plan, &"banheiro")
	# rule: kitchen on the living room
	if _shared(cozinha.rect, sala.rect).y < 1.4:
		return {}
	# rule: bathroom on a bedroom
	var near_bed := false
	for r: Dictionary in rooms:
		if r.kind == &"quarto" and _shared(banho.rect, r.rect).y >= 1.0:
			near_bed = true
	if not near_bed:
		return {}
	if not _doors(plan):
		return {}
	return plan


static func _shuffled(a: Array) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


static func _width(s: Dictionary, tier := "pequena") -> float:
	var rg: Array = TIERS[tier].width[s.kind]
	var lo: float = rg[0]
	var hi: float = rg[1]
	var steps := int(round((hi - lo) / 0.5))
	return lo + 0.5 * _rng.randi_range(0, steps)


static func _room(s: Dictionary, rect: Rect2, band: int) -> Dictionary:
	var r := s.duplicate()
	r.rect = rect
	r.band = band
	r.keep = []      # keep-out rects (doors, dock, the robot's start)
	r.doors = []     # the doors' keep-out rects (where the robot comes in)
	r.placed = []    # [Rect2, gap] obstacles already placed (group footprints)
	r.pieces = []    # Rect2 of every solid piece (and wall stubs, the dock): the per-piece gap rule
	r.open_span = {} # side -> Vector2(lo, hi): the open part of an open side (the rest is wall)
	r.items = []     # output items
	r.open = [false, false, false, false]  # sides with no wall (left, back, right, front)
	return r


static func _find(plan: Dictionary, kind: StringName) -> Dictionary:
	for r: Dictionary in plan.rooms:
		if r.kind == kind:
			return r
	return {}


## Shared edge of two rects: Vector2(start, length) along it ((0, 0) if they only touch at a corner).
## Its line and axis come from _shared_line.
static func _shared(a: Rect2, b: Rect2) -> Vector2:
	var l := _shared_line(a, b)
	return Vector2(l.lo, l.hi - l.lo) if not l.is_empty() else Vector2.ZERO


## {axis: "x" (a vertical line x = c) or "z", c, lo, hi, a_side: side index of `a` it is on}
static func _shared_line(a: Rect2, b: Rect2) -> Dictionary:
	const E := 0.001
	if absf(a.end.x - b.position.x) < E or absf(b.end.x - a.position.x) < E:
		var lo := maxf(a.position.y, b.position.y)
		var hi := minf(a.end.y, b.end.y)
		if hi - lo > E:
			var right := absf(a.end.x - b.position.x) < E
			return {"axis": "x", "c": a.end.x if right else a.position.x, "lo": lo, "hi": hi, "a_side": 2 if right else 0}
	if absf(a.end.y - b.position.y) < E or absf(b.end.y - a.position.y) < E:
		var lo := maxf(a.position.x, b.position.x)
		var hi := minf(a.end.x, b.end.x)
		if hi - lo > E:
			var front := absf(a.end.y - b.position.y) < E
			return {"axis": "z", "c": a.end.y if front else a.position.y, "lo": lo, "hi": hi, "a_side": 3 if front else 1}
	return {}


## Doors and walls between rooms. Each room gets one door, to the living room if it shares a wall with it,
## else to a room already reached (never the bathroom). The open kitchen gets no wall at all.
static func _doors(plan: Dictionary) -> bool:
	var rooms: Array = plan.rooms
	var sala := _find(plan, &"sala")
	var reached := {sala.name: true}
	var walls: Array = []   # [from, to, door centres, a, b]
	var linked := {}        # "a|b" -> door centre (or "open")
	# 1. rooms on the living room
	var order := rooms.filter(func(r: Dictionary) -> bool: return r.kind != &"sala")
	for pass_i in 3:
		for r: Dictionary in order:
			if reached.has(r.name):
				continue
			var best: Dictionary = {}
			for o: Dictionary in rooms:
				if o == r or not reached.has(o.name) or o.kind == &"banheiro":
					continue
				if pass_i == 0 and o.kind != &"sala":
					continue
				if r.kind == &"quarto" and o.kind == &"cozinha" and pass_i < 2:
					continue  # a bedroom through the kitchen only as the last resort
				var l := _shared_line(r.rect, o.rect)
				if l.is_empty() or l.hi - l.lo < DOOR_W + 2.0 * (DOOR_MARGIN - DOOR_W * 0.5):
					continue
				best = o
				break
			if best.is_empty():
				continue
			reached[r.name] = true
			var l := _shared_line(r.rect, best.rect)
			if r.kind == &"cozinha" and plan.open_k and best.kind == &"sala":
				linked[_key(r, best)] = "open"
				r.open[l.a_side] = true
				best.open[_opposite(l.a_side)] = true
				r.open_span[l.a_side] = Vector2(l.lo, l.hi)  # the rest of that side is still a wall
				best.open_span[_opposite(l.a_side)] = Vector2(l.lo, l.hi)
				continue
			var lo: float = l.lo + DOOR_MARGIN
			var hi: float = l.hi - DOOR_MARGIN
			var pick := _rng.randf()
			var cdoor: float = lo if pick < 0.35 else (hi if pick < 0.7 else (lo + hi) * 0.5)
			cdoor = snappedf(cdoor, 0.05)
			linked[_key(r, best)] = cdoor
			_door_keep(r, l, cdoor)
			_door_keep(best, l, cdoor)
	if reached.size() != rooms.size():
		return false
	# 2. a wall on every shared edge (with its door, if any)
	for i in rooms.size():
		for j in range(i + 1, rooms.size()):
			var a: Dictionary = rooms[i]
			var b: Dictionary = rooms[j]
			var l := _shared_line(a.rect, b.rect)
			if l.is_empty():
				continue
			var k: Variant = linked.get(_key(a, b), null)
			if k is String:
				continue  # open kitchen
			var p0 := Vector2(l.c, l.lo) if l.axis == "x" else Vector2(l.lo, l.c)
			var p1 := Vector2(l.c, l.hi) if l.axis == "x" else Vector2(l.hi, l.c)
			walls.append([p0, p1, [] if k == null else [k]])
	plan.walls = walls
	plan.links = linked
	return true


static func _key(a: Dictionary, b: Dictionary) -> String:
	var n := [String(a.name), String(b.name)]
	n.sort()
	return "|".join(n)


static func _opposite(side: int) -> int:
	return (side + 2) % 4


## Keep-out zone of a door on the room's side of the wall `l`.
static func _door_keep(r: Dictionary, l: Dictionary, cdoor: float) -> void:
	var w := DOOR_W + 0.2
	var rr: Rect2 = r.rect
	if l.axis == "x":
		var inside := 1.0 if rr.get_center().x > l.c else -1.0
		var x0: float = l.c if inside > 0.0 else l.c - DOOR_KEEP
		r.keep.append(Rect2(x0, cdoor - w * 0.5, DOOR_KEEP, w))
		r.doors.append(r.keep.back())
	else:
		var inside := 1.0 if rr.get_center().y > l.c else -1.0
		var z0: float = l.c if inside > 0.0 else l.c - DOOR_KEEP
		r.keep.append(Rect2(cdoor - w * 0.5, z0, w, DOOR_KEEP))
		r.doors.append(r.keep.back())


# --- placement engine ----------------------------------------------------------------------------

## The floor a room's pieces may use: inside its walls (partitions are centred on their line, the outer
## back / left / right walls stand outside it), kept GAP off an open side.
static func _usable(plan: Dictionary, r: Dictionary) -> Rect2:
	var rect: Rect2 = r.rect
	var W: float = plan.w
	var D: float = plan.d
	var ins := [PART, PART, PART, PART]
	if absf(rect.position.x + W * 0.5) < 0.001:
		ins[0] = 0.0
	if absf(rect.position.y + D * 0.5) < 0.001:
		ins[1] = 0.0
	if absf(rect.end.x - W * 0.5) < 0.001:
		ins[2] = 0.0
	for s in 4:
		ins[s] += WALL_CLEAR  # nothing touches a wall face: the skirting and the window sills stick out
		if r.open[s]:
			ins[s] = GAP
	return Rect2(rect.position.x + ins[0], rect.position.y + ins[1], rect.size.x - ins[0] - ins[2], rect.size.y - ins[1] - ins[3])


## A group: [[piece id, local pos (Vector2 x, z), local yaw deg, extra], ...] and its footprint (back = -Z).
static func _group(items: Array) -> Dictionary:
	var fr := Rect2()
	var first := true
	for it: Array in items:
		var ex: Dictionary = it[3] if it.size() > 3 else {}
		var fp: Array = ex["r"] if ex.has("r") else PIECES[it[0]].r
		var r := _rot_rect(_r(fp), it[2])
		r.position += it[1]
		fr = r if first else fr.merge(r)
		first = false
	return {"items": items, "rect": fr}


static func _r(a: Array) -> Rect2:
	return Rect2(a[0], a[1], a[2] - a[0], a[3] - a[1])


## Godot's yaw: local (x, z) turned by `deg` about +Y.
static func _rot(v: Vector2, deg: float) -> Vector2:
	var t := deg_to_rad(deg)
	var o := Vector2(v.x * cos(t) + v.y * sin(t), -v.x * sin(t) + v.y * cos(t))
	return Vector2(snappedf(o.x, 0.0001), snappedf(o.y, 0.0001))


static func _rot_rect(r: Rect2, deg: float) -> Rect2:
	var a := _rot(r.position, deg)
	var out := Rect2(a, Vector2.ZERO)
	for p: Vector2 in [Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		out = out.expand(_rot(p, deg))
	return out


## Yaw that turns local -Z (a group's back) onto the side's outward normal.
const SIDE_YAW := [90.0, 0.0, -90.0, 180.0]


## Tall pieces (fridge, bunk bed, wardrobes) hide the room from the camera: their back goes only on
## a room's left or back side (top-left / top-right on screen), so they are seen from the front (human).
const TALL_H := 0.9


static func _tall(g: Dictionary) -> bool:
	for it: Array in g.items:
		if float(PIECES.get(it[0], {}).get("h", 0.0)) >= TALL_H:
			return true
	return false


## Is the room's side s on the house's back (z = -d/2) or left (x = -w/2) outer wall?
static func _outer_side(plan: Dictionary, r: Dictionary, s: int) -> bool:
	var rr: Rect2 = r.rect
	match s:
		0: return absf(rr.position.x + float(plan.w) * 0.5) < 0.01
		1: return absf(rr.position.y + float(plan.d) * 0.5) < 0.01
	return false


## Every flush spot on the room's walls for group g: [[world rect, pos, yaw, side], ...]
static func _wall_spots(plan: Dictionary, r: Dictionary, g: Dictionary, sides := [0, 1, 2, 3]) -> Array:
	var u := _usable(plan, r)
	var out: Array = []
	for s: int in sides:
		# tall pieces only flush on the house's own back or left wall (seen from the camera, never in mid-house)
		if r.open[s] or (_tall(g) and not _outer_side(plan, r, s)):
			continue
		var yaw: float = SIDE_YAW[s]
		var gr := _rot_rect(g.rect, yaw)
		var along_x := s == 1 or s == 3
		var lo: float = (u.position.x - gr.position.x) if along_x else (u.position.y - gr.position.y)
		var hi: float = (u.end.x - gr.end.x) if along_x else (u.end.y - gr.end.y)
		if hi < lo - 0.0001:
			continue
		var fixed: float
		match s:
			0: fixed = u.position.x - gr.position.x
			1: fixed = u.position.y - gr.position.y
			2: fixed = u.end.x - gr.end.x
			_: fixed = u.end.y - gr.end.y
		var ts: Array = [lo, hi]
		var t := lo + 0.05
		while t < hi:
			ts.append(t)
			t += 0.05
		for tv: float in ts:
			var pos := Vector2(tv, fixed) if along_x else Vector2(fixed, tv)
			out.append([Rect2(gr.position + pos, gr.size), pos, yaw, s])
	return out


## Free-standing spots on a grid (yaw 0 / 90 / 180 / -90 as given).
static func _free_spots(plan: Dictionary, r: Dictionary, g: Dictionary, yaws := [0.0, 90.0]) -> Array:
	var u := _usable(plan, r)
	var out: Array = []
	for yaw: float in yaws:
		var gr := _rot_rect(g.rect, yaw)
		var x := u.position.x - gr.position.x
		while x <= u.end.x - gr.end.x + 0.0001:
			var z := u.position.y - gr.position.y
			while z <= u.end.y - gr.end.y + 0.0001:
				var pos := Vector2(x, z)
				out.append([Rect2(gr.position + pos, gr.size), pos, yaw, -1])
				z += 0.1
			x += 0.1
	return out


## Distance between two rects (0 when they touch or overlap).
static func _sep(a: Rect2, b: Rect2) -> float:
	var dx := maxf(b.position.x - a.end.x, a.position.x - b.end.x)
	var dz := maxf(b.position.y - a.end.y, a.position.y - b.end.y)
	if dx > 0.0 and dz > 0.0:
		return sqrt(dx * dx + dz * dz)
	return maxf(maxf(dx, dz), 0.0)


static func _overlaps(a: Rect2, b: Rect2) -> bool:
	var i := a.intersection(b)
	return i.size.x > 0.002 and i.size.y > 0.002


## The placement rule: inside the room, flush or GAP off every wall / piece, off the keep-out zones.
static func _ok(plan: Dictionary, r: Dictionary, wr: Rect2, gap := GAP) -> bool:
	var u := _usable(plan, r)
	if wr.position.x < u.position.x - 0.001 or wr.position.y < u.position.y - 0.001 \
			or wr.end.x > u.end.x + 0.001 or wr.end.y > u.end.y + 0.001:
		return false
	var gaps := [wr.position.x - u.position.x, wr.position.y - u.position.y, u.end.x - wr.end.x, u.end.y - wr.end.y]
	for s in 4:
		if r.open[s]:
			continue
		if gaps[s] > FLUSH and gaps[s] < gap:
			return false
	for k: Rect2 in r.keep:
		if _overlaps(k, wr):
			return false
	for p: Array in r.placed:
		var pr: Rect2 = p[0]
		if _overlaps(pr, wr):
			return false
		var d := _sep(pr, wr)
		if d > FLUSH and d < maxf(gap, p[1]):
			return false
	return true


## Places group g at the best valid spot of `spots` by `mode`; false if none fits.
## Modes: "any", "corner" (flush on two walls), "mid" (middle of its wall), "near" (touching `anchor`),
## "far" (far from the doors), "centre" (nearest the room centre).
static func _place(plan: Dictionary, r: Dictionary, g: Dictionary, spots: Array, mode := "any", anchor := Rect2(), gap := GAP, pal := &"") -> Dictionary:
	var ok: Array = spots.filter(func(s: Array) -> bool: return _ok(plan, r, s[0], gap) and _pieces_ok(plan, r, g, s[1], s[2], gap))
	if ok.is_empty():
		return {}
	var u := _usable(plan, r)
	var score := func(s: Array) -> float:
		var wr: Rect2 = s[0]
		match mode:
			"corner":
				var n := 0
				for v: float in [wr.position.x - u.position.x, wr.position.y - u.position.y, u.end.x - wr.end.x, u.end.y - wr.end.y]:
					if v <= FLUSH:
						n += 1
				return float(n) * 10.0 + _rng.randf()
			"mid":
				return -wr.get_center().distance_to(_side_mid(u, s[3])) + _rng.randf() * 0.2
			"near":
				return (10.0 if _sep(anchor, wr) <= FLUSH else 0.0) - wr.get_center().distance_to(anchor.get_center()) * 0.1 + _rng.randf() * 0.05
			"far":
				var dmin := 99.0
				for k: Rect2 in r.keep:
					dmin = minf(dmin, _sep(k, wr))
				return dmin + _rng.randf() * 0.3
			"centre":
				return -wr.get_center().distance_to(u.get_center()) + _rng.randf() * 0.1
		return _rng.randf()
	# best first; the first spot that keeps the room's floor in one piece the robot can reach wins
	var scored: Array = ok.map(func(s: Array) -> Array: return [score.call(s), s])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for k in mini(scored.size(), CONNECT_TRIES):
		var s: Array = scored[k][1]
		if _connected(plan, r, s[0]):
			return _commit(r, g, s, gap, pal)
	return {}


const CONNECT_TRIES := 12
const ROBOT_R := 0.17
const CELL := 0.05


## True if, with `extra` placed too, every spot of the room's floor the robot fits on is reachable from
## its doors (and open sides): no closed-off corner, no door blocked from the inside.
static func _connected(plan: Dictionary, r: Dictionary, extra: Rect2) -> bool:
	var u := _usable(plan, r)
	for s in 4:  # an open side is walkable right up to the line
		if r.open[s]:
			match s:
				0: u = Rect2(r.rect.position.x, u.position.y, u.end.x - r.rect.position.x, u.size.y)
				1: u = Rect2(u.position.x, r.rect.position.y, u.size.x, u.end.y - r.rect.position.y)
				2: u.size.x = r.rect.end.x - u.position.x
				3: u.size.y = r.rect.end.y - u.position.y
	var obst: Array = r.placed.map(func(p: Array) -> Rect2: return p[0])
	obst.append(extra)
	var nx := int(floor(u.size.x / CELL))
	var nz := int(floor(u.size.y / CELL))
	if nx <= 0 or nz <= 0:
		return false
	var free := PackedByteArray()
	free.resize(nx * nz)
	var seen := PackedByteArray()
	seen.resize(nx * nz)
	var queue: Array[int] = []
	var nfree := 0
	for j in nz:
		for i in nx:
			var p := u.position + Vector2(i + 0.5, j + 0.5) * CELL
			# walls: the robot's centre keeps its radius off every closed side
			if (not r.open[0] and p.x < u.position.x + ROBOT_R) or (not r.open[2] and p.x > u.end.x - ROBOT_R) \
					or (not r.open[1] and p.y < u.position.y + ROBOT_R) or (not r.open[3] and p.y > u.end.y - ROBOT_R):
				continue
			var hit := false
			for o: Rect2 in obst:
				var q := Vector2(clampf(p.x, o.position.x, o.end.x), clampf(p.y, o.position.y, o.end.y))
				if q.distance_squared_to(p) < ROBOT_R * ROBOT_R:
					hit = true
					break
			if hit:
				continue
			var k := j * nx + i
			free[k] = 1
			nfree += 1
			var seed := false
			for d: Rect2 in r.doors:
				if d.has_point(p):
					seed = true
			if (r.open[0] and i == 0) or (r.open[2] and i == nx - 1) or (r.open[1] and j == 0) or (r.open[3] and j == nz - 1):
				seed = true
			if seed:
				seen[k] = 1
				queue.append(k)
	if queue.is_empty():
		return false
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
			if free[n] == 1 and seen[n] == 0:
				seen[n] = 1
				queue.append(n)
	return nfree - queue.size() <= 3  # a cell or three lost to the grid in a tight robot-wide gap


## World rects of a group's solid pieces at (pos, yaw); the ramp's free foot ("acesso") is not one.
static func _piece_rects(g: Dictionary, pos: Vector2, yaw: float) -> Array:
	var out: Array = []
	for it: Array in g.items:
		if it[0] == "box:acesso":
			continue
		var ex: Dictionary = it[3] if it.size() > 3 else {}
		var fp: Array = ex["r"] if ex.has("r") else PIECES[it[0]].r
		var lr := _rot_rect(_r(fp), it[2])
		lr.position += it[1]
		var wr := _rot_rect(lr, yaw)
		wr.position += pos
		out.append(wr)
	return out


## Facing gap between two rects (their projections overlap on one axis); -1 when they overlap, INF
## when they only meet corner to corner (a diagonal pinch leaves no slot to get stuck in).
static func _facing_gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(b.position.x - a.end.x, a.position.x - b.end.x)
	var dz := maxf(b.position.y - a.end.y, a.position.y - b.end.y)
	if dx > 0.0 and dz > 0.0:
		return INF
	if dx <= 0.0 and dz <= 0.0:
		return -1.0
	return maxf(dx, dz)


static func _bad_gap(d: float, gap: float) -> bool:
	return d > FLUSH and d < gap - 0.001


## The human's rule for every piece (not only the group's outline): each solid piece is flush on a wall /
## a piece, or a robot-wide gap away from it (the robot is 0.34 m). Pieces of one group may overlap
## (chairs tucked under a table) but not leave a slot between them either.
static func _pieces_ok(plan: Dictionary, r: Dictionary, g: Dictionary, pos: Vector2, yaw: float, gap := GAP) -> bool:
	var u := _usable(plan, r)
	var mine := _piece_rects(g, pos, yaw)
	for i in mine.size():
		var a: Rect2 = mine[i]
		var gaps := [a.position.x - u.position.x, a.position.y - u.position.y, u.end.x - a.end.x, u.end.y - a.end.y]
		var tucked := false  # a piece tucked into another of its group (a chair under a desk) leans on it
		for j in mine.size():
			tucked = tucked or (j != i and _overlaps(a, mine[j]))
		for s in 4:
			if not r.open[s] and not tucked and _bad_gap(gaps[s], gap):
				return false
		for b: Rect2 in r.pieces:
			if _bad_gap(_facing_gap(a, b), gap):
				return false
		for j in range(i + 1, mine.size()):
			if _bad_gap(_facing_gap(a, mine[j]), gap):
				return false
	return true


## An open side is open only where the two rooms meet: the rest of it is still a wall (the living room's
## back side is open to the kitchen but walled to the bathroom). Those stubs become solid pieces.
static func _wall_stubs(plan: Dictionary, r: Dictionary) -> void:
	var rect: Rect2 = r.rect
	for s: int in r.open_span:
		var sp: Vector2 = r.open_span[s]
		var along_x := s == 1 or s == 3
		var lo0: float = rect.position.x if along_x else rect.position.y
		var hi0: float = rect.end.x if along_x else rect.end.y
		for seg: Vector2 in [Vector2(lo0, sp.x), Vector2(sp.y, hi0)]:
			if seg.y - seg.x < 0.01:
				continue
			var w: Rect2
			match s:
				0: w = Rect2(rect.position.x, seg.x, (PART + WALL_CLEAR), seg.y - seg.x)
				1: w = Rect2(seg.x, rect.position.y, seg.y - seg.x, (PART + WALL_CLEAR))
				2: w = Rect2(rect.end.x - (PART + WALL_CLEAR), seg.x, (PART + WALL_CLEAR), seg.y - seg.x)
				_: w = Rect2(seg.x, rect.end.y - (PART + WALL_CLEAR), seg.y - seg.x, (PART + WALL_CLEAR))
			r.placed.append([w, GAP])
			r.pieces.append(w)


static func _side_mid(u: Rect2, s: int) -> Vector2:
	match s:
		0: return Vector2(u.position.x, u.get_center().y)
		1: return Vector2(u.get_center().x, u.position.y)
		2: return Vector2(u.end.x, u.get_center().y)
		3: return Vector2(u.get_center().x, u.end.y)
	return u.get_center()


## Writes the group's pieces as output items (world pos and yaw) and marks its footprint.
static func _commit(r: Dictionary, g: Dictionary, spot: Array, gap: float, pal: StringName) -> Dictionary:
	var wr: Rect2 = spot[0]
	var pos: Vector2 = spot[1]
	var yaw: float = spot[2]
	r.placed.append([wr, gap])
	r.pieces.append_array(_piece_rects(g, pos, yaw))
	for it: Array in g.items:
		var lp := _rot(it[1], yaw) + pos
		var y := wrapf(yaw + float(it[2]), -180.0, 180.0)
		var extra: Dictionary = it[3] if it.size() > 3 else {}
		r.items.append({"id": it[0], "pos": Vector3(lp.x, extra.get("y", 0.0), lp.y), "yaw": y, "pal": extra.get("pal", pal), "extra": extra})
	return {"rect": wr, "pos": pos, "yaw": yaw, "side": spot[3]}


# --- recipes -------------------------------------------------------------------------------------

static func _furnish(c: Dictionary, plan: Dictionary) -> bool:
	var st := HouseStyles.get_set(c.style)
	plan.style_set = st
	plan.ramp_done = false
	var full: bool = c.get("furniture", "full") != "fixed"
	# (the dock, the front door and the wall stubs come with the plan: plan_for)
	plan.rugs = []
	# the persian rug (a "Lavagem de tapete" job) goes down before the furniture: it is the job
	_rng.seed = _room_seed(plan, c, "persa")
	if &"tapete_persa" in c.get("dirt", []):
		var persa := false
		var cands: Array = [_find(plan, &"sala")] + plan.rooms.filter(func(q: Dictionary) -> bool: return q.kind == &"quarto")
		# a room whose furniture does not fit round the rug fails the attempt: the next one starts elsewhere
		for i in int(plan.attempt) % cands.size():
			cands.push_back(cands.pop_front())
		for r: Dictionary in cands:
			if _rug(plan, r, st, 2, true):
				persa = true
				break
		if not persa:
			return false
	for r: Dictionary in plan.rooms:
		# each room its own stream (re-rolling one moves no other), and its own retries
		var ok := false
		for sub in ROOM_TRIES:
			var snap: Dictionary = r.duplicate(true)
			_rng.seed = _room_seed(plan, c, r.get("key", String(r.kind))) + sub
			match r.kind:
				&"sala": ok = _sala(c, plan, r, st, full)
				&"cozinha": ok = _cozinha(c, plan, r, st)
				&"banheiro": ok = _banheiro(c, plan, r)
				&"quarto": ok = _quarto(c, plan, r, st, full)
			if ok:
				break
			r.clear()
			r.merge(snap)
		if not ok:
			if OS.get_environment("HG_DEBUG") == "1":
				print("HG: ", r.kind, " ", r.get("key", ""), " ", r.rect, " não coube")
			return false
	# decor rugs: from the style and the room, not from the dirt (the dirt only says how much washing)
	_rng.seed = _room_seed(plan, c, "tapetes")
	if full:
		var chance: float = 0.3 + 0.1 * (st.get("rugs", []) as Array).size()  # busier styles, more rugs
		for r: Dictionary in plan.rooms:
			if plan.rugs.size() >= 3:
				break
			var p := chance if r.kind == &"sala" else chance * 0.6 if r.kind == &"quarto" else 0.0
			if _rng.randf() < p:
				_rug(plan, r, st, 1)
	if not full:
		_boxes(plan)
	elif _rng.randf() < 0.75:
		_ramp(plan)
	return true


## The ramp (max one per house): a low chest on a wall with a fallen cushion as the ramp, crumbs on top,
## the cushion's foot kept free. Living room first, then the bedrooms.
static func _ramp(plan: Dictionary) -> void:
	var where: Array = [_find(plan, &"sala")] + _shuffled(plan.rooms.filter(func(q: Dictionary) -> bool: return q.kind == &"quarto"))
	for r: Dictionary in where:
		var bau := _group([["box:bau", Vector2.ZERO, 0.0], ["box:rampa", Vector2(0.7, 0.0), 0.0], ["box:acesso", Vector2(1.25, 0.0), 0.0]])
		var placed := _place(plan, r, bau, _wall_spots(plan, r, bau), "far")
		if placed.is_empty():
			continue
		plan.ramp_done = true
		var top := _rot_rect(_r(PIECES["box:bau"].r), placed.yaw)
		top.position += placed.pos
		plan.top = {"rect": top, "y": float(PIECES["box:bau"].h), "room": r.name}
		return


## Front door in the living room's front wall, near one end; the dock pad out in the room by a back wall.
static func _dock(plan: Dictionary) -> bool:
	var s := _find(plan, &"sala")
	var u := _usable(plan, s)
	var rect: Rect2 = s.rect
	var D: float = plan.d
	var left := _rng.randf() < 0.5
	var door_x: float = rect.position.x + DOOR_MARGIN + 0.1 if left else rect.end.x - DOOR_MARGIN - 0.1
	door_x = snappedf(door_x, 0.05)
	plan.front_door = door_x
	s.keep.append(Rect2(door_x - (DOOR_W + 0.2) * 0.5, D * 0.5 - DOOR_KEEP, DOOR_W + 0.2, DOOR_KEEP))
	s.doors.append(s.keep.back())
	# the entry (human: "the houses have no entrance"; the front wall is cut away by the camera): a closed
	# door on the living room's left or back outer wall, seen from the camera, a doormat before it, the
	# dock beside it (you know where you came in). No such wall: the front door stays the entry.
	plan.entry = {}
	var rooms_in: Array = [s] + plan.rooms.filter(func(q: Dictionary) -> bool: return q.kind == &"quarto") + plan.rooms.filter(func(q: Dictionary) -> bool: return q.kind == &"cozinha")  # the kitchen last: its back wall holds the fridge
	for er: Dictionary in rooms_in:
		if not plan.entry.is_empty():
			break
		var erect: Rect2 = er.rect
		for side: int in _shuffled([0, 1]):
			if not _outer_side(plan, er, side):
				continue
			var along_x := side == 1
			var lo: float = (erect.position.x if along_x else erect.position.y) + ENTRY_W * 0.5 + 0.25
			var hi: float = (erect.end.x if along_x else erect.end.y) - ENTRY_W * 0.5 - 0.25
			var cands: Array = []
			var t := snappedf(lo, 0.05)
			while t <= hi + 0.0001:
				var w := ENTRY_W + 0.2
				var keep := Rect2(t - w * 0.5, erect.position.y, w, DOOR_KEEP) if along_x else Rect2(erect.position.x, t - w * 0.5, DOOR_KEEP, w)
				var free := true
				for k: Rect2 in er.keep:
					free = free and not _overlaps(k, keep)
				if free:
					cands.append([t, keep])
				t += 0.05
			if cands.is_empty():
				continue
			var pick: Array = cands[_rng.randi() % cands.size()]
			er.keep.append(pick[1])
			er.doors.append(pick[1])
			plan.entry = {"side": side, "t": pick[0], "room": er.name}
			break
	if plan.entry.is_empty():
		return false  # no room with a back or left outer wall: another plan
	for er: Dictionary in rooms_in:  # the dock goes by the entry, in its room
		if er.name == plan.entry.room:
			s = er
			rect = er.rect
			u = _usable(plan, er)
			break
	# the dock (DockPad: a flat round pad, r 0.27, no collision) a little out into the room by a back
	# wall, clearly visible (human: not deep in a corner, not by the front wall that hides it). A clear
	# DOCK_CLEAR radius round it, the robot's start beside it, on the room side.
	var sides: Array = _shuffled([0, 1]) + [2]
	var door_at := Vector2.INF  # the entry's centre on the floor
	if not plan.entry.is_empty():
		var es: int = plan.entry.side
		sides.erase(es)
		sides.push_front(es)
		door_at = Vector2(float(plan.entry.t), rect.position.y) if es == 1 else Vector2(rect.position.x, float(plan.entry.t))
	for side: int in sides:
		if s.open[side]:
			continue
		var inward: Vector2 = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][side]
		var along_x := side == 1
		var lo: float = (u.position.x if along_x else u.position.y) + 0.6
		var hi: float = (u.end.x if along_x else u.end.y) - 0.6
		var wall: Vector2 = [Vector2(u.position.x, 0), Vector2(0, u.position.y), Vector2(u.end.x, 0)][side]
		var spots: Array = []
		var t := lo
		while t <= hi + 0.0001:
			var c := Vector2(t, wall.y + DOCK_OUT) if along_x else Vector2(wall.x + inward.x * DOCK_OUT, t)
			var st := c + inward * 0.6
			var zone := Rect2(c - Vector2(DOCK_CLEAR, DOCK_CLEAR), Vector2(DOCK_CLEAR, DOCK_CLEAR) * 2.0).merge(Rect2(st - Vector2(0.25, 0.25), Vector2(0.5, 0.5)))
			var free := true
			for k: Rect2 in s.keep:
				free = free and not _overlaps(k, zone)
			for p: Rect2 in s.pieces:
				free = free and _sep(p, zone) >= GAP
			if free and u.encloses(zone):
				spots.append([c, st, zone])
			t += 0.1
		if spots.is_empty():
			continue
		var pick: Array = spots[_rng.randi() % spots.size()]
		if door_at != Vector2.INF:  # by the entry: the nearest spot to the door
			spots.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).distance_to(door_at) < (b[0] as Vector2).distance_to(door_at))
			pick = spots[0]
		plan.dock = Vector3(pick[0].x, 0.0, pick[0].y)
		plan.dock_yaw = [180.0, 90.0, 0.0][side]  # dock +X (its back) -> the wall
		plan.start = pick[1]
		s.keep.append(pick[2])
		return true
	return false


static func _sala(c: Dictionary, plan: Dictionary, r: Dictionary, st: Dictionary, full: bool) -> bool:
	if not full:
		return true
	var sofas: Array = st.get("sofa", [&"sofa_3"])
	var kind: StringName = sofas[_rng.randi() % sofas.size()]
	var recipe := _rng.randi() % 4  # 0 sofa + TV, 1 sofa + armchair + TV, 2 sofa + coffee table + TV, 3 sofa + pouf(s)
	if _rng.randf() < float(st.get("armchair", 0.0)) * 0.6:
		recipe = 1
	if _rng.randf() < float(st.get("puff", 0.0)):
		recipe = 3
	var tries := [kind, &"sofa_3", &"sofa_2", &"sofa_1"]
	var sofa: Dictionary = {}
	for k: StringName in tries:
		var g := _group([["furn:" + k, Vector2.ZERO, -90.0]])
		sofa = _place(plan, r, g, _wall_spots(plan, r, g), "mid")
		if not sofa.is_empty():
			break
	if sofa.is_empty():
		return false
	var front_dir := _rot(Vector2(0, 1), sofa.yaw)  # the way the sofa looks
	var srect: Rect2 = sofa.rect
	# TV on the opposite wall, facing the sofa
	if st.get("tv", "media") != "nenhuma":
		var tv := _group([[_rack_id(), Vector2.ZERO, 90.0, {"tv": true}]])
		var opp := _opposite(sofa.side)
		var spots := _wall_spots(plan, r, tv, [opp])
		var placed := _place(plan, r, tv, spots, "near", Rect2(srect.get_center() + front_dir * 3.0, Vector2.ZERO))
		if placed.is_empty():
			# free-standing, facing the sofa from 1.6 m
			var p := srect.get_center() + front_dir * (_extent(srect, front_dir) + 1.6)
			var yaw: float = SIDE_YAW[opp]
			var gr := _rot_rect(tv.rect, yaw)
			_place(plan, r, tv, [[Rect2(gr.position + p, gr.size), p, yaw, -1]])
	# designer pass (human: a room as full as its size and the story ask, seating facing its focus)
	var big := _usable(plan, r).get_area() >= 9.0
	var focus := srect.get_center() + front_dir * (_extent(srect, front_dir) + 0.9)  # the middle of the seating group
	if recipe == 1 or (big and _rng.randf() < 0.5):
		_armchair(plan, r, srect, front_dir, focus, sofa.side)
	if recipe == 2 or (recipe in [0, 1] and _rng.randf() < (0.7 if big else 0.4)):
		var mt := _group([["box:mesinha", Vector2.ZERO, 0.0]])
		var off := _extent(srect, front_dir) + 0.45 + 0.22
		var p := srect.get_center() + front_dir * off
		var yaw := sofa.yaw as float
		var gr := _rot_rect(mt.rect, yaw)
		_place(plan, r, mt, [[Rect2(gr.position + p, gr.size), p, yaw, -1]])
	if recipe == 3:
		for i in _rng.randi_range(1, 2):
			var pf := _group([["box:puff", Vector2.ZERO, 0.0]])
			_place(plan, r, pf, _free_spots(plan, r, pf), "near", srect)
	# a side table at the sofa's end; a bookcase on a back wall in a big room
	if big or _rng.randf() < 0.4:
		var stg := _group([["box:mesa_lateral", Vector2.ZERO, 0.0]])
		_place(plan, r, stg, _wall_spots(plan, r, stg, [sofa.side]), "near", srect)
	if big and _rng.randf() < 0.6:
		var es := _group([["box:estante", Vector2.ZERO, 0.0]])
		_place(plan, r, es, _wall_spots(plan, r, es), "far")
	# plants in free corners
	for i in _rng.randi_range(1, 2):
		var pl := _group([["bathroom/plant", Vector2.ZERO, _rng.randf_range(0, 90)]])
		_place(plan, r, pl, _wall_spots(plan, r, pl), "corner")
	return true


## The armchair joins the seating group (human: not alone in a corner facing nothing): beside the sofa's
## end, a little forward, turned (15 degree steps) to face the group's focus (between sofa and TV).
static func _armchair(plan: Dictionary, r: Dictionary, srect: Rect2, front: Vector2, focus: Vector2, side: int) -> void:
	var arm := _group([["furn:sofa_1", Vector2.ZERO, -90.0]])
	var along := Vector2(front.y, -front.x)
	var spots: Array = []
	for sgn: float in [-1.0, 1.0]:
		for a: float in [0.2, 0.35, 0.5, 0.7, 0.9]:
			for o: float in [0.1, 0.35, 0.6, 0.85]:
				var p := srect.get_center() + along * sgn * (_extent(srect, along) + 0.5 + a) + front * o
				var dv := focus - p
				var yaw := snappedf(rad_to_deg(atan2(dv.x, dv.y)), 15.0)
				var gr := _rot_rect(arm.rect, yaw)
				spots.append([Rect2(gr.position + p, gr.size), p, yaw, -1])
	if _place(plan, r, arm, spots, "near", Rect2(focus, Vector2.ZERO)).is_empty():
		var sd: int = side
		_place(plan, r, arm, _wall_spots(plan, r, arm, [(sd + 1) % 4, (sd + 3) % 4, sd]), "near", srect)  # on a wall by the sofa


## How far a rect reaches from its centre along direction d (an axis).
static func _extent(r: Rect2, d: Vector2) -> float:
	return absf(d.x) * r.size.x * 0.5 + absf(d.y) * r.size.y * 0.5


static func _cozinha(c: Dictionary, plan: Dictionary, r: Dictionary, st: Dictionary) -> bool:
	# the full kitchen is a hard rule (a fridge or a frigobar, a sink, a stove); tiny and small houses may use
	# the compact pieces (blender-robo 18/12: frigobar, 2-burner stove with an oven)
	var compact: float = {"micro": 1.0, "pequena": 0.5}.get(String(plan.get("tier", _tier(c))), 0.0)
	var fridge := "kitchen/fridge"
	if _rng.randf() < compact:
		fridge = "eletro:frigobar_retro" if _rng.randf() < 0.5 else "eletro:frigobar_cubo"
	var stove := "eletro:fogao_2bocas_forno" if _rng.randf() < compact else "kitchen/stove"
	var runs := [
		[fridge, "kitchen/countertop_sink", stove, "kitchen/countertop_single"],
		[fridge, "kitchen/countertop_sink", stove],
		["kitchen/countertop_sink", stove, "kitchen/countertop_single"],
		["kitchen/countertop_sink", stove],
	]
	var recipe := _rng.randi() % 3  # 0 straight run, 1 L (fridge on the side wall), 2 island (moderna) / table
	var island: bool = c.style == &"moderna" and _rng.randf() < 0.7
	var run: Dictionary = {}
	for k in range(0 if recipe == 0 else 2, runs.size()):
		var g := _run(runs[k])
		run = _place(plan, r, g, _wall_spots(plan, r, g), "corner")
		if not run.is_empty():
			run.items = runs[k]
			break
	if run.is_empty():
		return false
	if not fridge in run.items:
		var fr := _group([[fridge, Vector2.ZERO, 0.0]])
		var sides := [(run.side + 1) % 4, (run.side + 3) % 4, run.side, _opposite(run.side)]
		if _place(plan, r, fr, _wall_spots(plan, r, fr, sides), "near", run.rect).is_empty():
			if _place(plan, r, fr, _wall_spots(plan, r, fr), "corner").is_empty():
				return false
	plan.sink = _item_pos(r, "kitchen/countertop_sink")
	if island:
		# an island with two stools on its free side (blockout stools: no model yet)
		var isl := _group([["kitchen/countertop_straight_A", Vector2(-0.4, 0), 0.0], ["kitchen/countertop_straight_A", Vector2(0.4, 0), 0.0],
			["box:banqueta", Vector2(-0.4, 0.45), 180.0], ["box:banqueta", Vector2(0.4, 0.45), 180.0]])
		if _place(plan, r, isl, _free_spots(plan, r, isl), "centre").is_empty():
			isl = _group([["kitchen/countertop_straight_A", Vector2(-0.4, 0), 0.0], ["kitchen/countertop_straight_A", Vector2(0.4, 0), 0.0]])
			_place(plan, r, isl, _free_spots(plan, r, isl), "centre")
	elif _rng.randf() < 0.7:
		var t := _rng.randi() % 2
		var g := _group([["kitchen/table_C", Vector2.ZERO, 0.0], ["kitchen/chair", Vector2(-0.43, 0), 90.0], ["kitchen/chair", Vector2(0.43, 0), -90.0]]) if t == 0 \
			else _group([["kitchen/table_A", Vector2.ZERO, 0.0], ["kitchen/chair", Vector2(-0.53, 0), 90.0], ["kitchen/chair", Vector2(0.53, 0), -90.0]])
		_place(plan, r, g, _free_spots(plan, r, g), "centre")
	return true


## A counter run: pieces side by side along local x, backs on the wall (local -Z at z = -0.3).
static func _run(ids: Array) -> Dictionary:
	var items: Array = []
	var x := 0.0
	var widths: Array = []
	for id: String in ids:
		var rr := _r(PIECES[id].r)
		widths.append(rr.size.x)
	var total := 0.0
	for w: float in widths:
		total += w
	x = -total * 0.5
	for i in ids.size():
		var id: String = ids[i]
		var rr := _r(PIECES[id].r)
		# backs aligned on z = -0.3 (the counters' back); the fridge is shallower
		var z := -0.3 - rr.position.y
		items.append([id, Vector2(x + widths[i] * 0.5, z), 0.0])
		x += widths[i]
	return _group(items)


static func _item_pos(r: Dictionary, id: String) -> Vector3:
	for it: Dictionary in r.items:
		if it.id == id:
			return it.pos
	return Vector3.INF


static func _banheiro(c: Dictionary, plan: Dictionary, r: Dictionary) -> bool:
	var small: bool = minf(r.rect.size.x, r.rect.size.y) < 2.0
	var recipe := _rng.randi() % 3  # 0 bath + toilet/sink run, 1 shower + toilet + sink run, 2 bath + separate toilet and sink
	if small and recipe != 1 and _rng.randf() < 0.5:
		recipe = 1
	if recipe == 1:
		var g := _group([["bathroom/shower", Vector2(-0.43, -0.21), 0.0], ["bathroom/toilet", Vector2(0.0, -0.185), 0.0],
			["bathroom/cabinet_bathroom", Vector2(0.5, -0.035), 0.0, {"s": 0.75}]])
		if _place(plan, r, g, _wall_spots(plan, r, g), "corner").is_empty():
			return false
	else:
		var bath := _group([["bathroom/bath", Vector2.ZERO, -90.0]])
		var b := _place(plan, r, bath, _wall_spots(plan, r, bath), "corner")
		if b.is_empty():
			return false
		if recipe == 0:
			var g := _group([["bathroom/toilet", Vector2(-0.3, -0.185), 0.0], ["bathroom/cabinet_bathroom", Vector2(0.2, -0.035), 0.0, {"s": 0.75}]])
			if _place(plan, r, g, _wall_spots(plan, r, g), "near", b.rect).is_empty():
				if _place(plan, r, g, _wall_spots(plan, r, g), "corner").is_empty():
					return false
		else:
			for id: String in ["bathroom/toilet", "bathroom/cabinet_bathroom"]:
				var g := _group([[id, Vector2.ZERO, 0.0, {"s": 0.75} if id == "bathroom/cabinet_bathroom" else {}]])
				if _place(plan, r, g, _wall_spots(plan, r, g), "near", b.rect).is_empty():
					return false
	# the bin goes on a wall next to the toilet / sink (human: not in the middle of the room); it stays a
	# loose prop the robot can push
	if _rng.randf() < 0.7:
		var g := _group([["bathroom/bin", Vector2.ZERO, 0.0]])
		_place(plan, r, g, _wall_spots(plan, r, g), "near", r.placed.back()[0])
	# the ducky: a loose toy, anywhere on free floor
	if _rng.randf() < 0.7:
		var p := _free_floor(plan, r, 0.15)
		if p != Vector2.INF:
			r.items.append({"id": "bathroom/ducky", "pos": Vector3(p.x, 0, p.y), "yaw": _rng.randf_range(-180, 180), "pal": &"", "extra": {}})
	r.puddles = true
	return true


## Bedrooms. Couple: bed centred on a wall with two nightstands / in a corner with one / plus a dresser.
## Kids: one bed in a corner + play rug; two: bunk bed, two beds with a nightstand between, or (a boy
## and a girl) the room split in two halves, one colour each.
static func _quarto(c: Dictionary, plan: Dictionary, r: Dictionary, st: Dictionary, full: bool) -> bool:
	if not full:
		return true
	var pal: StringName = st.get("palette", &"menta")
	var sub: StringName = r.sub
	var kids: Array = r.get("kids", [])
	if sub == &"escritorio":
		return _escritorio(plan, r, st)
	if sub == &"bebe":
		return _bebe(plan, r)
	if sub == &"criancas" and kids.size() > 1 and _split_kids(r) and maxf(r.rect.size.x, r.rect.size.y) >= 3.0:
		var snap: Dictionary = r.duplicate(true)
		if _split_room(plan, r, kids):
			return true
		r.clear()  # no room for the halves: two beds or a bunk bed instead
		r.merge(snap)
	if sub == &"criancas" or sub == &"bebe":
		var deco: Dictionary = HouseStyles.KID_DECOR[&"bebe" if sub == &"bebe" else kids[0].gender]
		pal = deco.palette
	var crit := ["furn:criado", Vector2.ZERO, 0.0]
	var bed_id := "furn:cama_casal" if sub == &"casal" else "furn:cama_solteiro"
	var g: Dictionary
	var mode := "mid"
	var recipe := _rng.randi() % 3
	if sub == &"criancas" and kids.size() > 1:
		if _rng.randf() < 0.5:
			g = _group([["furn:beliche", Vector2.ZERO, 0.0]])
			mode = "corner"
		else:
			# two beds a robot-wide aisle apart (a nightstand between them left a slot along the beds: human rule)
			g = _group([["furn:cama_solteiro", Vector2(-0.52, 0), 0.0], ["furn:cama_solteiro", Vector2(0.52, 0), 0.0],
				["furn:criado", Vector2(1.0, -0.47), 0.0, {"lamp": true}]])
	elif sub == &"casal" and recipe != 1:
		g = _group([["furn:cama_casal", Vector2.ZERO, 0.0], ["furn:criado", Vector2(-0.68, -0.47), 0.0, {"lamp": true}],
			["furn:criado", Vector2(0.68, -0.47), 0.0]])
	else:
		var sx := -1.0 if _rng.randf() < 0.5 else 1.0
		var bw: float = PIECES[bed_id].r[2]
		g = _group([[bed_id, Vector2.ZERO, 0.0], ["furn:criado", Vector2(sx * (bw + 0.16), -0.47), 0.0, {"lamp": true}]])
		mode = "corner"
	var bed := _place(plan, r, g, _wall_spots(plan, r, g), mode, Rect2(), GAP, pal)
	if bed.is_empty():
		# fall back: the bed alone in a corner
		g = _group([[bed_id if sub != &"criancas" or kids.size() < 2 else "furn:beliche", Vector2.ZERO, 0.0]])
		bed = _place(plan, r, g, _wall_spots(plan, r, g), "corner", Rect2(), GAP, pal)
		if bed.is_empty() and sub == &"criancas" and kids.size() > 1:
			# the bunk is tall (back or left outer wall only): two beds side by side instead
			g = _group([["furn:cama_solteiro", Vector2(-0.52, 0), 0.0], ["furn:cama_solteiro", Vector2(0.52, 0), 0.0]])
			bed = _place(plan, r, g, _wall_spots(plan, r, g), "corner", Rect2(), GAP, pal)
		if bed.is_empty():
			return false
	if sub == &"casal" and recipe == 2:
		var dresser := _group([[_rack_id(), Vector2.ZERO, 90.0]])
		_place(plan, r, dresser, _wall_spots(plan, r, dresser, [_opposite(bed.side)]), "mid", Rect2(), GAP, pal)
	if sub == &"casal" and _usable(plan, r).get_area() >= 8.0:
		var wr := _group([["box:guarda_roupa", Vector2.ZERO, 0.0]])
		_place(plan, r, wr, _wall_spots(plan, r, wr), "far", Rect2(), GAP, pal)
	# flexible bedroom (human): cribs next to the bed, the kids' beds in the parents' room of a 1-bedroom
	# house
	# (hard: every child sleeps somewhere; the room is re-rolled, and a house too small for the family is
	# swapped for a bigger plan in build)
	for i in int(r.get("cribs", 0)):
		var cg := _group([["box:berco", Vector2.ZERO, 0.0]])
		if _place(plan, r, cg, _wall_spots(plan, r, cg), "near", bed.rect, GAP, pal).is_empty():
			return false
	for i in int(r.get("extra_beds", 0)):
		var eg := _group([["furn:cama_solteiro", Vector2.ZERO, 0.0]])
		if _place(plan, r, eg, _wall_spots(plan, r, eg), "corner", Rect2(), GAP, pal).is_empty():
			return false
	if int(r.get("extra_beds", 0)) > 0 or int(r.get("cribs", 0)) > 0:
		r.toys = 1
	if sub in [&"criancas", &"bebe"]:
		r.play_rug = HouseStyles.KID_DECOR[&"bebe" if sub == &"bebe" else kids[0].gender].rug
		r.toys = 2
	var pl := _group([["bathroom/plant", Vector2.ZERO, _rng.randf_range(0, 90)]])
	if _rng.randf() < 0.6:
		_place(plan, r, pl, _wall_spots(plan, r, pl), "corner")
	var p := _free_floor(plan, r, 0.2)
	if p != Vector2.INF and _rng.randf() < 0.6:
		r.items.append({"id": "bathroom/slippers", "pos": Vector3(p.x, 0, p.y), "yaw": _rng.randf_range(-180, 180), "pal": &"", "extra": {}})
	return true



## The baby's room: the crib(s) on a wall, a nightstand with a lamp beside, a play rug and toys.
static func _bebe(plan: Dictionary, r: Dictionary) -> bool:
	var deco: Dictionary = HouseStyles.KID_DECOR[&"bebe"]
	var g := _group([["box:berco", Vector2.ZERO, 0.0], ["furn:criado", Vector2(0.56, -0.088), 0.0, {"lamp": true}]])
	var crib := _place(plan, r, g, _wall_spots(plan, r, g), "mid", Rect2(), GAP, deco.palette)
	if crib.is_empty():
		g = _group([["box:berco", Vector2.ZERO, 0.0]])
		crib = _place(plan, r, g, _wall_spots(plan, r, g), "corner", Rect2(), GAP, deco.palette)
		if crib.is_empty():
			return false
	for i in range(1, int(r.get("cribs", 1))):  # twins
		var cg := _group([["box:berco", Vector2.ZERO, 0.0]])
		_place(plan, r, cg, _wall_spots(plan, r, cg), "near", crib.rect, GAP, deco.palette)
	r.play_rug = deco.rug
	r.toys = 2
	return true


## The office: a desk with its chair on a wall, a shelf (the rack) on another, a plant.
static func _escritorio(plan: Dictionary, r: Dictionary, st: Dictionary) -> bool:
	var pal: StringName = st.get("palette", &"menta")
	var g := _group([["box:escrivaninha", Vector2.ZERO, 0.0], ["kitchen/chair", Vector2(0.0, 0.3), 180.0]])
	var desk := _place(plan, r, g, _wall_spots(plan, r, g), "mid", Rect2(), GAP, pal)
	if desk.is_empty():
		return false
	var shelf := _group([[_rack_id(), Vector2.ZERO, 90.0]])
	_place(plan, r, shelf, _wall_spots(plan, r, shelf), "corner", Rect2(), GAP, pal)
	var pl := _group([["bathroom/plant", Vector2.ZERO, _rng.randf_range(0, 90)]])
	_place(plan, r, pl, _wall_spots(plan, r, pl), "corner")
	return true


## A rack by shape (VARIANTS["rack"].shape), drawn in the room's stream: its footprint is its own.
static func _rack_id() -> String:
	var shapes: Array = VARIANTS["rack"].shape
	return "furn:rack_" + shapes[_rng.randi() % shapes.size()]

static func _split_kids(r: Dictionary) -> bool:
	var kids: Array = r.get("kids", [])
	return kids.size() > 1 and kids[0].gender != kids[1].gender


## A boy and a girl: the room in two halves along its long side, a bed in each, each half its colours.
static func _split_room(plan: Dictionary, r: Dictionary, kids: Array) -> bool:
	var rect: Rect2 = r.rect
	var along_x := rect.size.x >= rect.size.y
	var halves: Array = []
	if along_x:
		var hw := floorf(rect.size.x * 0.5 / 0.5) * 0.5  # on the grid: the halves of 3.5 m are 1.5 + 2.0
		halves = [Rect2(rect.position, Vector2(hw, rect.size.y)), Rect2(rect.position + Vector2(hw, 0), Vector2(rect.size.x - hw, rect.size.y))]
	else:
		var hd := rect.size.y * 0.5
		halves = [Rect2(rect.position, Vector2(rect.size.x, hd)), Rect2(rect.position + Vector2(0, hd), Vector2(rect.size.x, rect.size.y - hd))]
	r.halves = []
	for i in 2:
		var deco: Dictionary = HouseStyles.KID_DECOR[kids[i].gender]
		# a pseudo-room for the half: the split line is open (no wall), the other walls as the room's
		var h := r.duplicate(false)
		h.rect = halves[i]
		h.open = (r.open as Array).duplicate()
		if along_x:
			h.open[2 if i == 0 else 0] = true
		else:
			h.open[3 if i == 0 else 1] = true
		h.items = []
		h.placed = r.placed  # shared: the halves see each other's pieces
		h.pieces = r.pieces
		h.keep = r.keep
		var g := _group([["furn:cama_solteiro", Vector2.ZERO, 0.0], ["furn:criado", Vector2(0.48, -0.47), 0.0, {"lamp": i == 0}]])
		var bed := _place(plan, h, g, _wall_spots(plan, h, g), "corner", Rect2(), GAP, deco.palette)
		if bed.is_empty():
			g = _group([["furn:cama_solteiro", Vector2.ZERO, 0.0]])
			bed = _place(plan, h, g, _wall_spots(plan, h, g), "corner", Rect2(), GAP, deco.palette)
			if bed.is_empty():
				return false
		r.items.append_array(h.items)
		r.halves.append({"rect": halves[i], "gender": kids[i].gender, "rug": deco.rug})
	r.toys = 2
	return true


## Moving out: only the fixed pieces stay, plus boxes along the walls of the living room and bedrooms.
static func _boxes(plan: Dictionary) -> void:
	for r: Dictionary in plan.rooms:
		if not r.kind in [&"sala", &"quarto"]:
			continue
		for i in _rng.randi_range(2, 4):
			var id: String = ["furn:caixa_p", "furn:caixa_m", "furn:caixa_g"][_rng.randi() % 3]
			var g := _group([[id, Vector2.ZERO, 0.0]])
			_place(plan, r, g, _wall_spots(plan, r, g), "corner" if i == 0 else "near", r.placed.back()[0] if not r.placed.is_empty() else Rect2())


## A random free floor point at least `margin` m off every piece, keep-out zone and wall; INF if none.
static func _free_floor(plan: Dictionary, r: Dictionary, margin: float) -> Vector2:
	var u := _usable(plan, r).grow(-margin - 0.05)
	if u.size.x <= 0.0 or u.size.y <= 0.0:
		return Vector2.INF
	for t in 40:
		var p := Vector2(_rng.randf_range(u.position.x, u.end.x), _rng.randf_range(u.position.y, u.end.y))
		var hit := false
		for o: Array in r.placed:
			if (o[0] as Rect2).grow(margin).has_point(p):
				hit = true
				break
		for k: Rect2 in r.keep:
			if k.has_point(p):
				hit = true
		if not hit:
			return p
	return Vector2.INF


# --- dirt ----------------------------------------------------------------------------------------

## The dirt story from the contract's tags: room extras (caked mud, oil-like wine stains, extra dust),
## puddles, stuck spots (gum, tape), rugs (the persian rug: one big one, 2 wash passes), toys, boxes.
static func _dirt(c: Dictionary, plan: Dictionary) -> void:
	var tags: Array = c.get("dirt", [])
	var st: Dictionary = plan.style_set
	plan.stuck = []
	plan.puddles = []
	plan.toys = []
	for r: Dictionary in plan.rooms:
		r.extra = {}
	var sala := _find(plan, &"sala")
	var coz := _find(plan, &"cozinha")
	var only_rug: bool = c.get("type", &"") == &"tapete"
	if only_rug:
		for r: Dictionary in plan.rooms:
			r.extra["clean"] = true
	for t: StringName in tags:
		if t in CAKED_TAGS:
			sala.extra["caked"] = true
			if t in [&"papinha"]:
				coz.extra["caked"] = true
			if t in [&"po_grosso", &"teia"]:
				for r: Dictionary in plan.rooms:
					r.extra["caked"] = true
		match t:
			&"vinho":
				sala.extra["oil"] = true   # wine: the degreaser stains
			&"louca":
				coz.extra["oil"] = true
			&"festa":
				for i in _rng.randi_range(3, 5):
					_stuck(plan, sala, &"chiclete")
				_stuck(plan, sala, &"adesivo")
			&"fita":
				for i in _rng.randi_range(2, 4):
					_stuck(plan, plan.rooms[_rng.randi() % plan.rooms.size()], &"fita")
			&"leite":
				_puddle(plan, coz)
			&"tapetes":
				for row: Array in plan.rugs:  # the decor rugs (by style, _furnish) need a deep wash
					if row[7] < 2:
						row[7] = 2
				if plan.rugs.is_empty():  # the job needs a rug: one in the living room
					_rug(plan, _find(plan, &"sala"), plan.style_set, 2)
	# the pet (PetMess, scripts/floor/pet_mess.gd): its bed in a living-room corner is the hotspot; hair in
	# the rooms (tag pelo), muddy paw prints from the front door to the bed and on into the house (pegadas)
	var pet: StringName = c.get("rooms", {}).get("pet", &"")
	if pet != &"" and (&"pelo" in tags or &"pegadas" in tags):
		var g := _group([["box:caminha", Vector2.ZERO, 0.0]])
		var bed := _place(plan, sala, g, _wall_spots(plan, sala, g), "corner")
		if not bed.is_empty():
			var hot := Vector3(bed.pos.x, 0, bed.pos.y)
			var rects: Array = []
			if &"pelo" in tags:
				for r: Dictionary in plan.rooms:
					rects.append(r.rect)
			var paths: Array = []
			if &"pegadas" in tags:
				var door := Vector3(plan.front_door, 0, plan.d * 0.5 - 0.15)
				paths.append(PackedVector3Array([door, door.lerp(hot, 0.5) + Vector3(0.3, 0, 0), hot]))
				for r: Dictionary in plan.rooms:  # one walk on into a room through its door
					if r.kind == &"quarto" and not (r.doors as Array).is_empty():
						var dc: Vector2 = (r.doors[0] as Rect2).get_center()
						paths.append(PackedVector3Array([hot, Vector3(dc.x, 0, dc.y), Vector3(r.rect.get_center().x, 0, r.rect.get_center().y)]))
						break
			plan.pet = {"rects": rects, "hot": hot, "paths": paths, "pet": pet, "seed": int(c.get("seed", 0)), "count": maxi(1, int(c.get("rooms", {}).get("pets", 1)))}  # hair to match "mora com 2 gatos"
	# bathroom puddles
	for r: Dictionary in plan.rooms:
		if r.get("puddles", false) and not only_rug:
			r.extra["puddles"] = true
			for i in _rng.randi_range(1, 3):
				_puddle(plan, r)
	# kids' play rugs, toys
	for r: Dictionary in plan.rooms:
		if r.has("halves"):
			for h: Dictionary in r.halves:
				var hr := r.duplicate(false)
				hr.rect = h.rect
				_rug(plan, hr, st, 1, false, h.rug)
		elif r.has("play_rug"):
			_rug(plan, r, st, 1, false, r.play_rug)
		# toys only where kids play (a toy block in the bathroom read as an unknown yellow block: human)
		if (&"brinquedos" in tags and r.kind in [&"sala", &"quarto"]) or r.has("toys"):
			for i in int(r.get("toys", 1)):
				if plan.toys.size() >= 4:
					break
				var g := _group([["box:brinquedo", Vector2.ZERO, 0.0]])
				var p := _place(plan, r, g, _free_spots(plan, r, g), "any")
				if not p.is_empty():
					r.items.pop_back()  # toy blocks are built by HouseLevel from toy_spots
					plan.toys.append(Vector3(p.pos.x, 0, p.pos.y))
	# dusty: crumbs, chips, sand, hair -> more stains
	var more := 0
	for t: StringName in [&"migalhas", &"salgadinho", &"areia", &"pelo", &"vasos", &"plantas", &"roupas"]:
		if t in tags:
			more += 1
	for r: Dictionary in plan.rooms:
		r.extra["stains"] = more


static func _stuck(plan: Dictionary, r: Dictionary, kind: StringName) -> void:
	var p := _free_floor(plan, r, 0.1)
	if p != Vector2.INF:
		plan.stuck.append([kind, Vector3(p.x, 0, p.y), _rng.randf_range(0, PI)])


static func _puddle(plan: Dictionary, r: Dictionary) -> void:
	var p := _free_floor(plan, r, 0.12)
	if p != Vector2.INF:
		plan.puddles.append(Vector3(p.x, p.y, _rng.randf_range(0.16, 0.26)))
		r.extra["puddles"] = true


## A rug in the open (RUG_GAP from everything) or flush on a wall. big = the persian rug (2 wash passes).
static func _rug(plan: Dictionary, r: Dictionary, st: Dictionary, passes: int, big := false, color := Color(0, 0, 0, 0)) -> bool:
	var u := _usable(plan, r)
	var sizes: Array = [Vector2(1.8, 1.2), Vector2(1.6, 1.1), Vector2(1.4, 1.0)] if big else [Vector2(1.2, 0.8), Vector2(1.0, 0.7), Vector2(0.8, 0.6)]
	if big and int(plan.get("attempt", 0)) >= 5:  # a small house: a smaller persian rug
		sizes = [Vector2(1.2, 0.9), Vector2(1.0, 0.8)]
	var cols: Array = st.get("rugs", [Color(0.85, 0.66, 0.4)])
	var base: Color = color if color.a > 0.0 else cols[_rng.randi() % cols.size()]
	for s: Vector2 in sizes:
		if s.x > u.size.x - 0.2 and s.y > u.size.x - 0.2:
			continue
		var g := _group([["rug", Vector2.ZERO, 0.0, {"r": [-s.x * 0.5, -s.y * 0.5, s.x * 0.5, s.y * 0.5]}]])
		var spots := _free_spots(plan, r, g)
		if big and (r.kind == &"quarto" or int(plan.get("attempt", 0)) >= 3):  # along a wall: the bed, or the sofa and the rest, get the middle
			spots = _wall_spots(plan, r, g)
		var p := _place(plan, r, g, spots, "centre", Rect2(), RUG_GAP)
		if p.is_empty():
			continue
		r.items.pop_back()
		var accent := base.lightened(0.55)
		var border := base.darkened(0.35)
		if big:  # persian: wine with gold, or the style's own
			base = Color(0.55, 0.16, 0.2)
			accent = Color(0.86, 0.68, 0.3)
			border = Color(0.24, 0.1, 0.16)
		var rr: Rect2 = p.rect
		plan.rugs.append([Vector3(rr.get_center().x, 0, rr.get_center().y), rr.size, false, 0.0, base, accent, border, passes])
		return true
	return false


# --- output --------------------------------------------------------------------------------------

## Parametric pieces (planos/casas_procedurais.md section 7): every piece carries a variant
##   {"color": {palette role: Color} (from the style), "finish": String, "shape": String}
## Options per piece (first = default); one option where only one exists today, so a new model variant
## is one more string here plus its look in CasaGeradaLevel._apply_variant.
const VARIANTS := {
	"sofa": {"finish": ["tecido", "couro"], "shape": ["padrao"]},
	# the TV rack: rack shape (drawn with the layout, _rack_id: its footprint) + its TV (model, colour, size)
	# (human, section 7; models by blender-robo, rack_<shape>.glb + tv_<model>.glb)
	"rack": {"finish": ["madeira_clara", "madeira_escura"], "shape": ["portas_puxador", "portas_correr", "baixo", "estreito"],
		"tv_model": ["monitor", "pezinhos", "fina", "tubo"], "tv_color": ["verde", "carvao"], "tv_size": ["tv_media", "tv_pequena", "tv_grande"]},
	"cama": {"finish": ["madeira_clara", "madeira_escura"], "shape": ["padrao"]},
	"criado": {"finish": ["madeira_clara", "madeira_escura"], "shape": ["padrao"]},
	"caixa": {"finish": ["papelao"], "shape": ["padrao"]},
	"bathroom/cabinet_bathroom": {"finish": ["ceramica"], "shape": ["quadrada"]},  # "redonda" when modelled
	"bathroom/toilet": {"finish": ["ceramica"], "shape": ["padrao"]},
	"bathroom/bath": {"finish": ["ceramica"], "shape": ["padrao"]},
	"bathroom/shower": {"finish": ["vidro"], "shape": ["padrao"]},
	"kitchen/table": {"finish": ["madeira_clara"], "shape": ["padrao"]},
	"kitchen/chair": {"finish": ["madeira_clara"], "shape": ["padrao"]},
	"kitchen/counter": {"finish": ["padrao"], "shape": ["padrao"]},
	"kitchen/fridge": {"finish": ["padrao"], "shape": ["padrao"]},
	"eletro": {"finish": ["creme", "menta", "coral", "inox"], "shape": ["padrao"]},  # frigobar, 2-burner stove (CasaGeradaLevel.ELETRO_COLOR)
}
## Finish odds per style (the rest of the time the first option).
const STYLE_FINISH := {
	&"classica": {"couro": 0.4, "madeira_escura": 0.5}, &"barroca": {"couro": 0.7, "madeira_escura": 0.8},
	&"gotica": {"couro": 0.6, "madeira_escura": 0.9}, &"portuguesa": {"couro": 0.2, "madeira_escura": 0.7},
	&"rustica": {"couro": 0.3, "madeira_escura": 0.6}, &"moderna": {"couro": 0.4, "madeira_escura": 0.2},
	&"hippie": {"couro": 0.05, "madeira_escura": 0.3}, &"praia": {"couro": 0.05, "madeira_escura": 0.1},
}
const TV_SHAPE := {"pequena": "tv_pequena", "media": "tv_media", "grande": "tv_grande"}


## The variant key of a piece id ("furn:sofa_l" -> "sofa", "kitchen/table_A" -> "kitchen/table").
static func _variant_key(id: String) -> String:
	var b := id.trim_prefix("furn:")
	for k: String in ["sofa", "cama", "beliche", "criado", "rack", "caixa"]:
		if b.begins_with(k):
			return "cama" if k == "beliche" else k
	if b.begins_with("eletro:"):
		return "eletro"
	if b.begins_with("kitchen/table"):
		return "kitchen/table"
	if b.begins_with("kitchen/countertop") or b == "kitchen/stove":
		return "kitchen/counter"
	return b


## One piece's variant: finish by the style's odds, shape (the TV by the style), a colour per piece.
static func _variant(id: String, style: StringName, st: Dictionary, vr: RandomNumberGenerator) -> Dictionary:
	var v: Dictionary = VARIANTS.get(_variant_key(id), {"finish": ["padrao"], "shape": ["padrao"]})
	var fin: Array = v.finish
	var finish: String = fin[0]
	var odds: Dictionary = STYLE_FINISH.get(style, {})
	for f: String in fin.slice(1):
		if vr.randf() < float(odds.get(f, 0.15)):
			finish = f
	var shape: String = v.shape[0]
	var out := {}
	if (v.shape as Array).size() > 1:
		shape = v.shape[vr.randi() % v.shape.size()]
	if _variant_key(id) == "rack":
		if id.begins_with("furn:rack_"):
			shape = id.trim_prefix("furn:rack_")  # drawn with the layout (its footprint): _rack_id
		# the TV: its size by the style (TV_SHAPE), model and colour drawn (the CRT goes with the old styles)
		out.tv_size = TV_SHAPE.get(st.get("tv", "media"), "tv_media")
		var models: Array = v.tv_model
		out.tv_model = "tubo" if style in [&"rustica", &"portuguesa", &"hippie"] and vr.randf() < 0.5 else models[vr.randi() % models.size()]
		out.tv_color = v.tv_color[vr.randi() % (v.tv_color as Array).size()]
	# colour: the upholstery from the style (its palette, or one of its rug colours for a little variety)
	var color := {}
	if _variant_key(id) in ["sofa", "cama"]:
		var pal := Furniture.palette(st.get("palette", &"menta"))
		var opts: Array = [pal[&"estofado"]] + (st.get("rugs", []) as Array)
		var role := &"estofado" if _variant_key(id) == "sofa" else &"coberta"
		color[role] = opts[0] if vr.randf() < 0.6 else opts[vr.randi() % opts.size()]
	out.merge({"color": color, "finish": finish, "shape": shape})
	return out


## HouseLevel data (see house.gd): the level copies these into its vars before building.
static func _to_level(c: Dictionary, plan: Dictionary) -> Dictionary:
	var st: Dictionary = plan.style_set
	var W: float = plan.w
	var D: float = plan.d
	var frng := RandomNumberGenerator.new()
	frng.seed = hash([int(c.get("seed", 0)), "piso"])
	var vrng := RandomNumberGenerator.new()  # variants: their own draw, so they never move the layout
	vrng.seed = hash([int(c.get("seed", 0)), "variante"])
	var rooms: Array = []
	var props: Array = []
	var furniture: Array = []
	var boxes: Array = []
	var appliances: Array = []  # the compact kitchen pieces (eletro:)
	for r: Dictionary in plan.rooms:
		var kind := {&"sala": "sala", &"cozinha": "cozinha", &"banheiro": "banheiro", &"quarto": "quarto"}[r.kind] as String
		var fid := HouseStyles.floor_for(c.style, kind, frng)
		var ex: Dictionary = r.extra.duplicate()
		if r.has("halves"):
			for i in 2:
				var h: Dictionary = r.halves[i]
				rooms.append(_row(fid, r.name if i == 0 else "", h.rect, ex))
		else:
			rooms.append(_row(fid, r.name, r.rect, ex))
		for it: Dictionary in r.items:
			var id: String = it.id
			var va := _variant(id, c.style, st, vrng)
			if id.begins_with("furn:"):
				furniture.append({"id": id.substr(5), "pos": it.pos, "yaw": it.yaw, "pal": it.pal, "lamp": it.extra.get("lamp", false), "tv": it.extra.get("tv", false), "variant": va})
			elif id.begins_with("eletro:"):
				appliances.append({"id": id.substr(7), "pos": it.pos, "yaw": it.yaw, "variant": va})
			elif id.begins_with("box:"):
				boxes.append({"id": id.substr(4), "pos": it.pos, "yaw": it.yaw, "pal": it.pal, "variant": va})
			else:
				var row: Array = [id, it.pos, it.yaw]
				row.append(it.extra.get("s", 1.0))
				row.append(va)  # [path, pos, yaw, scale, variant]
				props.append(row)
	# the yard in front: grass, soil or paving by the style
	var yard: String = HouseStyles.floor_for(c.style, "fora", frng)
	if (c.get("tasks", []) as Array).any(func(t: Dictionary) -> bool: return t.get("id", &"") == &"extra_cortador"):
		yard = "Grass004"  # the mowing bonus needs a lawn (human: give the house grass, never drop the bonus)
	var ynames := {"Grass004": "Jardim", "Ground037": "Quintal", "PavingStones138": "Calçada"}
	var yex := {"grass": true} if yard == "Grass004" else ({"soil": true, "clean": true} if yard == "Ground037" else {})
	if c.get("type", &"") == &"tapete":
		yex["clean"] = true
	var yd: float = float(TIERS.get(String(plan.get("tier", "pequena")), {}).get("yard", YARD_D))
	rooms.append(_row(yard, ynames.get(yard, "Entrada"), Rect2(-W * 0.5, D * 0.5, W, yd), yex))
	# walls: room edges, the front wall with the front door, the yard's edges
	var parts: Array = plan.walls.duplicate()  # (house.gd closes the joints: _end_overlap)
	parts.append([Vector2(-W * 0.5, D * 0.5), Vector2(W * 0.5, D * 0.5), [plan.front_door]])
	parts.append([Vector2(-W * 0.5, D * 0.5), Vector2(-W * 0.5, D * 0.5 + yd), []])
	parts.append([Vector2(-W * 0.5, D * 0.5 + yd), Vector2(W * 0.5, D * 0.5 + yd), []])
	# windows: the style's family (WallLayout, fase1 18/12), on the tall walls, over each room touching them,
	# off the pieces that reach the sill (fridge, bunk bed; a tall window starts low)
	var ws: Dictionary = _window_style(c, vrng)
	plan.win = WallLayout.window(ws)
	var back_w: Array = []
	var left_w: Array = []
	for r: Dictionary in plan.rooms:
		var rect: Rect2 = r.rect
		if absf(rect.position.y + D * 0.5) < 0.001:
			var x := _window_spot(r, rect.position.x, rect.end.x, true, plan)
			if x != INF:
				back_w.append(x)
		if absf(rect.position.x + W * 0.5) < 0.001:
			var z := _window_spot(r, rect.position.y, rect.end.y, false, plan)
			if z != INF:
				left_w.append(z)
	var top: Dictionary = plan.get("top", {})
	return {
		"seed": c.get("seed", 0), "style": c.style, "wall": st.get("wall", TestRoom.WALL), "trim": st.get("trim", TestRoom.TRIM),
		"palette": st.get("palette", &"menta"), "house_w": W, "house_d": D, "yard_d": yd, "rooms": rooms, "partitions": parts,
		"props": props, "furniture": furniture, "boxes": boxes, "puddles": plan.puddles, "rugs": plan.rugs,
		"stuck_spots": plan.stuck, "toy_spots": plan.toys, "dock_pos": plan.dock, "dock_yaw": plan.dock_yaw,
		"start": Vector3(plan.start.x, 0, plan.start.y), "back_windows": back_w, "left_windows": left_w, "top": top,
		"plan": plan.rooms.map(func(r: Dictionary) -> Dictionary: return {"name": r.name, "kind": r.kind, "sub": r.sub, "rect": r.rect}),
		"pet": plan.get("pet", {}),
		"entry": _entry_out(plan),
		"appliances": appliances, "tier": plan.get("tier", "pequena"),
		"window_style": ws,
		"grass": rooms.any(func(row: Array) -> bool: return (row[6] as Dictionary).get("grass", false)),  # (the mowing extra needs it)
		"links": plan.links, "dark": c.get("dark", false),
		"gaps": plan.rooms.map(func(r: Dictionary) -> Dictionary: return {"name": r.name, "u": _usable(plan, r), "open": r.open, "pieces": r.pieces}),
		"solids": plan.rooms.reduce(func(acc: Array, r: Dictionary) -> Array: return acc + r.placed.map(func(p: Array) -> Rect2: return p[0]), []),
	}


static func _row(fid: String, name: String, rect: Rect2, ex: Dictionary) -> Array:
	var tile := 1.5
	var speed := 1.0
	var poro := 0.5
	for f: Array in TestRoom.FLOORS:
		if f[0] == fid:
			tile = f[2]
			speed = f[3]
			poro = f[4]
	if FloorVariants.INFO.has(fid):  # the variant ids (FloorVariants): [label, tile m, porosity]
		tile = float(FloorVariants.INFO[fid][1])
		poro = float(FloorVariants.INFO[fid][2])
	if fid == "azulejo_branco":
		tile = 1.0
		poro = 0.1
	elif fid == "azulejo_xadrez":
		tile = 2.0
		poro = 0.1
	return [fid, name, rect, tile, speed, poro, ex]


## A window centre along a tall wall for room r (plan.win: the style's width and sill), clear of the pieces
## that reach its sill near that wall; INF if none fits.
static func _window_spot(r: Dictionary, lo: float, hi: float, back: bool, plan: Dictionary) -> float:
	var win: Dictionary = plan.get("win", {"w": 1.1, "sill": 0.55})
	var WIN: float = win.w
	var sill: float = win.sill
	if hi - lo < WIN + 0.36:
		return INF
	var mid := (lo + hi) * 0.5
	var sink: Vector3 = plan.get("sink", Vector3.INF)
	if r.kind == &"cozinha" and back and sink != Vector3.INF and sink.x > lo + WIN * 0.5 and sink.x < hi - WIN * 0.5:
		mid = sink.x  # the window over the sink
	for off: float in [0.0, -0.4, 0.4, -0.8, 0.8]:
		var c := snappedf(mid + off, 0.05)
		if c - WIN * 0.5 < lo + 0.18 or c + WIN * 0.5 > hi - 0.18:  # w/2 + 0.12 off the joint's face (WallLayout)
			continue
		var clear := true
		for it: Dictionary in r.items:
			var key: String = it.id
			if not PIECES.has(key) or float(PIECES[key].h) < sill - 0.02:  # below the sill
				continue
			var p: Vector3 = it.pos
			var near_wall: bool = (p.z < -plan.d * 0.5 + 0.8) if back else (p.x < -plan.w * 0.5 + 0.8)
			var along := p.x if back else p.z
			if near_wall and absf(along - c) < WIN * 0.5 + 0.45:
				clear = false
		var en: Dictionary = plan.get("entry", {})
		if not en.is_empty() and int(en.side) == (1 if back else 0) and absf(float(en.t) - c) < (WIN + ENTRY_W) * 0.5 + 0.2:
			clear = false
		if clear:
			return c
	return INF


## The entry for the level: {"pos": the door's centre on the wall's inner face (floor level), "yaw": the way
## into the room (deg, 0 = +Z), "wall": true for a closed door on an outer wall, false for the front door}.
static func _entry_out(plan: Dictionary) -> Dictionary:
	var en: Dictionary = plan.get("entry", {})
	if en.is_empty():
		return {"pos": Vector3(plan.front_door, 0, plan.d * 0.5), "yaw": 180.0, "wall": false}
	if int(en.side) == 1:
		return {"pos": Vector3(en.t, 0, -plan.d * 0.5), "yaw": 0.0, "wall": true}
	return {"pos": Vector3(-plan.w * 0.5, 0, en.t), "yaw": 90.0, "wall": true}




## The window family by style (WallLayout.WINDOW_SHAPES / MULLIONS / FRAMES): [shapes, mullions, frame].
const WINDOWS := {
	&"moderna": [[&"big", &"wide"], &"none", &"black"],
	&"portuguesa": [[&"tall"], &"grid", &"white"],
	&"hippie": [[&"square", &"classic"], &"cross", &"pine"],
	&"classica": [[&"classic"], &"cross", &"white"],
	&"barroca": [[&"tall", &"classic"], &"grid", &"walnut"],
	&"gotica": [[&"tall"], &"grid", &"black"],
	&"rustica": [[&"square", &"classic"], &"cross", &"oak"],
	&"praia": [[&"big", &"square"], &"none", &"white"],
	&"oficina_tapetes": [[&"wide"], &"none", &"white"],
}
static func _window_style(c: Dictionary, vr: RandomNumberGenerator) -> Dictionary:
	var w: Array = WINDOWS.get(StringName(c.get("style", &"")), [])
	if w.is_empty():
		return {}  # the classic window
	var shapes: Array = w[0]
	return {"shape": shapes[vr.randi() % shapes.size()], "mullions": w[1], "frame": w[2]}


## The house size tier from the contract: micro (a kitnet), pequena (P), media (M), grande (G). A P job for
## one person with no kids is a kitnet half the time (by its seed); "PP" asks for one outright.
static func _tier(c: Dictionary) -> String:
	var size := String(c.get("size", "P"))
	if size == "PP":
		return "micro"
	if size == "M":
		return "media"
	if size == "GG":
		return "enorme"
	if size == "G":
		return "grande"
	var rooms: Dictionary = c.get("rooms", {})
	var alone: bool = c.get("household", &"") in [&"solteiro", &"artista", &"domino", &"colecionador", &"colecionador_vasos"]
	if alone and (rooms.get("kids", []) as Array).is_empty() and int(rooms.get("bedrooms", 1)) <= 1 and absi(hash([int(c.get("seed", 0)), "kitnet"])) % 2 == 0:
		return "micro"
	return "pequena"


# --- the rug workshop (colecao_tapetes) ----------------------------------------------------------

## The rug collector's job is not a house (human, 18/12): a rug-washing workshop like the YouTube rug
## cleaning garages: one big bright room, white walls, a light floor, the contract's rugs laid on it as a
## mosaic with even gaps (every gap >= SHOP_GAP: the robot drives between them without the hop module).
const SHOP_GAP := 0.5            ## rug to rug and rug to wall (>= RUG_GAP)
const SHOP_STRIP := 0.8          ## extra floor along the back and left walls: the entry door and the dock
const SHOP_STYLE := &"oficina_tapetes"  ## a HouseStyles set (the coordinator's); missing -> OFICINA below
const OFICINA := {"label": "Oficina de tapetes", "floors": {"sala": ["cimento_queimado"], "fora": ["Concrete034"]},
	"wall": Color(0.97, 0.97, 0.96), "trim": Color(0.82, 0.84, 0.86), "palette": &"ceu"}


static func _workshop(c: Dictionary) -> Dictionary:
	c = c.duplicate()
	if HouseStyles.SETS.has(SHOP_STYLE):
		c.style = SHOP_STYLE  # its floors and windows (_to_level reads c.style)
	var specs: Array = c.get("rugs", [])
	var hs := int(c.get("house_seed", c.get("seed", 0)))
	_rng.seed = hash([hs, "oficina"])
	# the room: the width whose mosaic gives a pleasant room (about 3:2, not too big)
	var best := {}
	var best_score := INF
	var w := 4.0
	while w <= 20.0:
		var m := _mosaic(specs, w - SHOP_STRIP - WALL_CLEAR * 2.0)
		if not m.is_empty():
			var D := maxf(4.0, ceilf((float(m.h) + SHOP_STRIP + WALL_CLEAR * 2.0) * 2.0) * 0.5)
			var score := absf(w / D - 1.5) + 0.012 * w * D
			if score < best_score:
				best_score = score
				best = {"w": w, "d": D, "m": m}
		w += 0.5
	if best.is_empty():
		push_warning("HouseGen: no workshop holds the rugs of client %d" % int(c.get("seed", 0)))
		return {}
	var W: float = best.w
	var D: float = best.d
	var room := _room({"kind": &"sala", "sub": &"oficina", "name": "Oficina"}, Rect2(-W * 0.5, -D * 0.5, W, D), 0)
	var plan := {"w": W, "d": D, "rooms": [room], "open_k": false, "tier": _tier(c), "walls": [], "links": [],
		"house_seed": hs, "client_seed": int(c.get("seed", 0)), "attempt": 0}
	if not _dock(plan):
		return {}
	var st: Dictionary = HouseStyles.SETS.get(SHOP_STYLE, OFICINA)
	plan.style_set = st
	plan.rugs = []
	plan.stuck = []
	plan.puddles = []
	plan.toys = []
	plan.pet = {}
	room.extra = {"clean": true}  # (a light, clean floor: the rugs are the job)
	# the mosaic: rows spread evenly over the floor past the strip; in each row, even gaps
	var x0 := -W * 0.5 + SHOP_STRIP + WALL_CLEAR
	var z0 := -D * 0.5 + SHOP_STRIP + WALL_CLEAR
	var iw := W - SHOP_STRIP - WALL_CLEAR * 2.0
	var ih := D - SHOP_STRIP - WALL_CLEAR * 2.0
	var rows: Array = best.m.rows
	var gz := (ih - float(best.m.h) + SHOP_GAP * (rows.size() + 1)) / float(rows.size() + 1)
	var out: Array = []
	var z := z0 + gz
	for row: Dictionary in rows:
		var used := 0.0
		for it: Array in row.items:
			used += (it[1] as Vector2).x
		var gx := (iw - used) / float(row.items.size() + 1)
		var x := x0 + gx
		for it: Array in row.items:
			var fp: Vector2 = it[1]
			var spec: Dictionary = (specs[it[0]] as Dictionary).duplicate()
			spec["pos"] = Vector3(x + fp.x * 0.5, 0.0, z + float(row.h) * 0.5)
			spec["yaw"] = it[2]
			out.append(spec)
			x += fp.x + gx
		z += float(row.h) + gz
	var lvl := _to_level(c, plan)
	lvl.rooms[0] = _row((st.floors.sala as Array)[0], "Oficina", room.rect, room.extra)  # (the fallback set is not in HouseStyles)
	lvl.rooms[1] = _row((st.floors.fora as Array)[0], "Pátio", lvl.rooms[1][2], {"clean": true})
	lvl.wall = st.wall
	lvl.trim = st.trim
	lvl.contract_rugs = out
	lvl.workshop = true
	# hooks for the workshop props (no models yet: Blender is queued): [name, pos, yaw]. A roll-up door in
	# the front wall, the hose and the squeegee rack on the right wall, the hanging rail high on the back wall.
	var fx: float = plan.front_door
	lvl.shop_props = [
		["Prop_RollDoor", Vector3(fx, 0.0, D * 0.5), 180.0],
		["Prop_Hose", Vector3(W * 0.5 - 0.1, 0.0, -D * 0.5 + 0.9), -90.0],
		["Prop_SqueegeeRack", Vector3(W * 0.5 - 0.1, 0.0, 0.3), -90.0],
		["Prop_Rail", Vector3(0.0, 1.7, -D * 0.5 + 0.1), 0.0],
	]
	return lvl


## Rows of rugs for a floor `iw` wide: [{h, items: [[rug index, footprint (as laid), yaw]]}], h = rows' heights
## plus SHOP_GAP between and round them. Deepest rugs first (rows of alike depth); a rug longer than the
## floor turns 90 degrees. {} when one never fits.
static func _mosaic(specs: Array, iw: float) -> Dictionary:
	var items: Array = []
	for i in specs.size():
		var fp := Rug.footprint(specs[i])
		var yaw := 0.0
		if fp.x + SHOP_GAP * 2.0 > iw:
			fp = Vector2(fp.y, fp.x)
			yaw = 90.0
		if fp.x + SHOP_GAP * 2.0 > iw:
			return {}
		items.append([i, fp, yaw])
	items.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Vector2).y > (b[1] as Vector2).y or ((a[1] as Vector2).y == (b[1] as Vector2).y and int(a[0]) < int(b[0])))
	var rows: Array = []
	var cur := {"h": 0.0, "items": [], "w": SHOP_GAP}
	for it: Array in items:
		var fp: Vector2 = it[1]
		if not cur.items.is_empty() and float(cur.w) + fp.x + SHOP_GAP > iw:
			rows.append(cur)
			cur = {"h": 0.0, "items": [], "w": SHOP_GAP}
		cur.items.append(it)
		cur.w = float(cur.w) + fp.x + SHOP_GAP
		cur.h = maxf(float(cur.h), fp.y)
	if not cur.items.is_empty():
		rows.append(cur)
	var h := SHOP_GAP
	for r: Dictionary in rows:
		h += float(r.h) + SHOP_GAP
	return {"rows": rows, "h": h}
