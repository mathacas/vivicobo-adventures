class_name BoxTable
extends RefCounted
## The gacha boxes and what is in them (planos/economia_desbloqueio.md, sections 2 and 3, provisional defaults:
## always a NEW item, the price is refunded when nothing is left). Pure data + the roll; no UI.
## Item = {key, name, rarity, kind (acc | fin | pat), slot, id}. Keys = Economy ownership keys: "<slot>:<id>" (accessories), "fin:<id>", "pat:<id>".
## The gacha scene rolls here (Economy.roll_box rolls a single key from a flat pool); Economy keeps the wallet and the unlocks.

const RARITIES: Array[StringName] = [&"comum", &"raro", &"epico", &"lendario"]
const RARITY_NAMES := {&"comum": "Comum", &"raro": "Raro", &"epico": "Épico", &"lendario": "Lendário"}

## Boxes: price in Vivico Tokens, items per box, odds in % per rarity, `needs` an Economy key that unlocks it (later boxes).
const BOXES := {
	&"caixinha": {"name": "Caixinha", "price": 100, "count": 3, "odds": {&"comum": 70, &"raro": 22, &"epico": 7, &"lendario": 1}},
	&"premium": {"name": "Caixinha Plus", "price": 250, "count": 1, "odds": {&"raro": 60, &"epico": 32, &"lendario": 8}},
	&"dourada": {"name": "Caixinha Pro Max", "price": 600, "count": 1, "odds": {&"epico": 75, &"lendario": 25}, "needs": &"caixa_dourada"},
}
const ORDER: Array[StringName] = [&"caixinha", &"premium", &"dourada"]

## Rarity of every rollable id; whatever is not here is free from the start (colours, Fosco, Plástico, Lisa, Bolinha...).
const FIN := {&"metal": &"comum", &"desenho": &"raro", &"brinquedo": &"raro", &"gelinho": &"raro", &"gotinha": &"raro",
	&"neon": &"raro", &"vidro": &"epico", &"geleia": &"epico", &"espelho": &"epico", &"holo": &"epico", &"holo2": &"epico",
	&"holo3": &"epico", &"liquido": &"lendario", &"raios": &"lendario", &"espelhinhos": &"lendario"}
const PAT := {&"bolinhas": &"comum", &"listras": &"comum", &"xadrez": &"comum", &"camuflado": &"comum", &"salpicado": &"comum",
	&"listras_andam": &"raro", &"galaxia": &"epico", &"fogo": &"epico", &"arco_iris": &"epico",
	&"galaxia_nebula": &"lendario", &"lava": &"lendario"}
const ACC := {
	&"antena": {&"bandeira_japao": &"comum", &"bandeira_portugal": &"comum", &"bandeira_italia": &"comum", &"bandeira_franca": &"comum",
		&"bandeira_alemanha": &"comum", &"bandeira_argentina": &"comum", &"bandeira_vermelha": &"comum", &"bandeira_azul": &"comum",
		&"bandeira_amarela": &"comum", &"pato": &"raro", &"estrela": &"raro", &"bandeira_corrida": &"raro", &"bandeira_arco_iris": &"raro"},
	&"chapeu": {&"bone_aba": &"comum", &"festa": &"comum", &"cartola": &"raro", &"natal": &"raro", &"pato": &"epico", &"baloes": &"lendario"},
	&"frente": {&"gravata": &"raro"},
	&"traseira": {&"aerofolio": &"epico"},
	&"asas": {&"aviao": &"raro", &"anjo": &"epico"},
}

static var _items: Array[Dictionary] = []


static func rarity_index(r: StringName) -> int:
	return RARITIES.find(r)


## The ownership key of a customizer option (cat = the customizer tab, id = the option), "" when no box gives it (always free).
static func key_for(cat: StringName, id: Variant) -> String:
	if id == null:
		return ""
	var k: String
	match cat:
		&"acabamento":
			k = "fin:%s" % id
		&"estampa":
			k = "pat:%s" % id
		_:
			k = "%s:%s" % [cat, id]
	for it in items():
		if it.key == k:
			return k
	return ""


## Every item the boxes can give (the whole roulette): 32 common, 14 rare, 12 epic, 6 legendary.
static func items() -> Array[Dictionary]:
	if not _items.is_empty():
		return _items
	for id: StringName in FIN:
		_items.append({"key": "fin:%s" % id, "name": RobotModel.FINISHES[id].name, "rarity": FIN[id], "kind": "fin", "slot": &"", "id": id})
	for id: StringName in PAT:
		_items.append({"key": "pat:%s" % id, "name": RobotModel.PATTERNS[id][1], "rarity": PAT[id], "kind": "pat", "slot": &"", "id": id})
	for slot: StringName in ACC:
		for id: StringName in ACC[slot]:
			_items.append({"key": "%s:%s" % [slot, id], "name": RobotModel.ACCESSORY_NAMES[slot].get(id, String(id)),
				"rarity": ACC[slot][id], "kind": "acc", "slot": slot, "id": id})
	# the billiard set: Bola 1..15 are common
	for n in range(1, 16):
		var id := StringName("bola%d" % n)
		_items.append({"key": "antena:%s" % id, "name": RobotModel.ACCESSORY_NAMES[&"antena"].get(id, "Bola %d" % n),
			"rarity": &"comum", "kind": "acc", "slot": &"antena", "id": id})
	return _items


static func count_of(rarity: StringName) -> int:
	var n := 0
	for it in items():
		if it.rarity == rarity:
			n += 1
	return n


static func _pick_rarity(odds: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var total := 0.0
	for r: StringName in odds:
		total += float(odds[r])
	var x := rng.randf() * total
	for r: StringName in RARITIES:
		if not odds.has(r):
			continue
		x -= float(odds[r])
		if x <= 0.0:
			return r
	return RARITIES[0]


## Rolls a box: {items: Array[Dictionary], refund: int}. `owned` is Callable(key) -> bool. Always new items: the rarity is
## rolled first, then an item among the ones not owned (nor already rolled); a complete rarity moves up to the next one;
## nothing left at all = the share of the price is refunded.
static func roll(tier: StringName, owned: Callable, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var box: Dictionary = BOXES[tier]
	var got: Array[Dictionary] = []
	var taken := {}
	var refund := 0
	for n in int(box.count):
		var r := _pick_rarity(box.odds, rng)
		var item := {}
		for ri in range(rarity_index(r), RARITIES.size()):
			var pool: Array[Dictionary] = []
			for it in items():
				if it.rarity == RARITIES[ri] and not taken.has(it.key) and not owned.call(it.key):
					pool.append(it)
			if not pool.is_empty():
				item = pool[rng.randi() % pool.size()]
				break
		if item.is_empty():
			refund += int(box.price) / int(box.count)
		else:
			taken[item.key] = true
			got.append(item)
	return {"items": got, "refund": refund}
