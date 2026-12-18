class_name HouseStyles
extends RefCounted
## House style sets for generated houses (planos/casas_procedurais.md): per style, the floors each room
## type may use (ids from TestRoom.FLOORS / RESTYLE; arte-pbr-packs adds variants and new sets later, a
## missing id falls back to the first one listed), wall and trim colours, the furniture palette
## (Furniture.PALETTES), rug colours, decor (Tiny Treats props), and furnishing preferences that HouseGen
## reads (open kitchen, sofa kind, TV size, the dad's armchair...). Pure data.

const DEFAULT := &"classica"

const SETS := {
	&"moderna": {
		"label": "Moderna",
		"floors": {"sala": ["cimento_queimado", "WoodFloor064"], "quarto": ["WoodFloor064"], "cozinha": ["cimento_queimado", "azulejo_branco"],
			"banheiro": ["azulejo_branco"], "fora": ["PavingStones138"]},
		"wall": Color(0.95, 0.95, 0.94), "trim": Color(0.78, 0.8, 0.82), "palette": &"ceu",
		"rugs": [Color(0.32, 0.34, 0.38), Color(0.86, 0.86, 0.84)],
		"decor": ["bathroom/plant"], "open_kitchen": 0.8, "sofa": [&"sofa_l", &"sofa_3"], "tv": "grande", "armchair": 0.1,
	},
	&"portuguesa": {
		"label": "Portuguesa",  # blue and white azulejos, terracotta, dark wood
		"floors": {"sala": ["WoodFloor051", "herringbone_parquet"], "quarto": ["WoodFloor051"], "cozinha": ["azulejo_xadrez", "azulejo_branco"],
			"banheiro": ["azulejo_branco"], "fora": ["PavingStones138"]},
		"wall": Color(0.98, 0.96, 0.9), "trim": Color(0.25, 0.42, 0.78), "palette": &"ceu",
		"rugs": [Color(0.24, 0.4, 0.78), Color(0.96, 0.94, 0.88)],
		"decor": ["bathroom/plant", "kitchen/pot"], "open_kitchen": 0.1, "sofa": [&"sofa_3", &"sofa_2"], "tv": "pequena", "armchair": 0.6,
	},
	&"hippie": {
		"label": "Hippie",  # warm colours, plants everywhere, rugs on rugs, cushions on the floor
		"floors": {"sala": ["Planks037A", "wood_floor_worn"], "quarto": ["Planks037A", "Carpet016"], "cozinha": ["azulejo_branco"],
			"banheiro": ["azulejo_branco"], "fora": ["Grass004"]},
		"wall": Color(0.99, 0.88, 0.7), "trim": Color(0.86, 0.5, 0.32), "palette": &"pessego",
		"rugs": [Color(0.92, 0.55, 0.3), Color(0.55, 0.72, 0.42), Color(0.82, 0.4, 0.55)],
		"decor": ["bathroom/plant", "bathroom/plant", "bathroom/candle"], "open_kitchen": 0.7, "sofa": [&"sofa_2", &"sofa_1"], "tv": "nenhuma", "armchair": 0.2, "puff": 0.9,
	},
	&"classica": {
		"label": "Clássica",
		"floors": {"sala": ["herringbone_parquet", "WoodFloor051"], "quarto": ["WoodFloor051", "Carpet016"], "cozinha": ["azulejo_xadrez"],
			"banheiro": ["azulejo_branco"], "fora": ["PavingStones138"]},
		"wall": Color(0.97, 0.9, 0.82), "trim": Color(0.98, 0.76, 0.62), "palette": &"pessego",
		"rugs": [Color(0.85, 0.66, 0.4), Color(0.62, 0.32, 0.3)],
		"decor": ["bathroom/plant", "kitchen/mug_red"], "open_kitchen": 0.2, "sofa": [&"sofa_3", &"sofa_l"], "tv": "media", "armchair": 0.7,
	},
	&"barroca": {
		"label": "Barroca",  # gold trim, wine reds, ornate rugs, the persian rug lives here
		"floors": {"sala": ["herringbone_parquet"], "quarto": ["herringbone_parquet", "Carpet016"], "cozinha": ["azulejo_xadrez"],
			"banheiro": ["azulejo_branco"], "fora": ["PavingStones138"]},
		"wall": Color(0.96, 0.88, 0.78), "trim": Color(0.86, 0.68, 0.3), "palette": &"rosa",
		"rugs": [Color(0.55, 0.16, 0.2), Color(0.86, 0.68, 0.3)],
		"decor": ["bathroom/candle", "bathroom/plant"], "open_kitchen": 0.0, "sofa": [&"sofa_3"], "tv": "pequena", "armchair": 0.9,
	},
	&"gotica": {
		"label": "Gótica",  # deep purple walls, black trim, candles (good with the "noite" modifier)
		"floors": {"sala": ["wood_floor_worn", "herringbone_parquet"], "quarto": ["wood_floor_worn"], "cozinha": ["azulejo_xadrez"],
			"banheiro": ["azulejo_branco"], "fora": ["Ground037"]},
		"wall": Color(0.42, 0.34, 0.5), "trim": Color(0.16, 0.14, 0.2), "palette": &"noite",
		"rugs": [Color(0.22, 0.12, 0.28), Color(0.5, 0.12, 0.18)],
		"decor": ["bathroom/candle", "bathroom/candle"], "open_kitchen": 0.0, "sofa": [&"sofa_3", &"sofa_2"], "tv": "pequena", "armchair": 0.8,
	},
	&"rustica": {
		"label": "Rústica",  # farmhouse: worn planks, terracotta, a muddy yard
		"floors": {"sala": ["Planks037A", "wood_floor_worn"], "quarto": ["Planks037A"], "cozinha": ["azulejo_branco", "PavingStones138"],
			"banheiro": ["azulejo_branco"], "fora": ["Grass004", "Ground037"]},
		"wall": Color(0.95, 0.89, 0.78), "trim": Color(0.55, 0.38, 0.24), "palette": &"menta",
		"rugs": [Color(0.62, 0.44, 0.3), Color(0.88, 0.8, 0.62)],
		"decor": ["bathroom/plant", "kitchen/pot"], "open_kitchen": 0.3, "sofa": [&"sofa_3", &"sofa_2"], "tv": "pequena", "armchair": 0.6,
	},
	&"praia": {
		"label": "Casa de praia",  # light floors, sea colours, sand as extra dirt
		"floors": {"sala": ["WoodFloor064", "azulejo_branco"], "quarto": ["WoodFloor064"], "cozinha": ["azulejo_branco"],
			"banheiro": ["azulejo_branco"], "fora": ["PavingStones138"]},
		"wall": Color(0.96, 0.98, 0.98), "trim": Color(0.42, 0.72, 0.82), "palette": &"menta",
		"rugs": [Color(0.42, 0.72, 0.82), Color(0.96, 0.9, 0.74)],
		"decor": ["bathroom/plant", "bathroom/towel_blue"], "open_kitchen": 0.8, "sofa": [&"sofa_l", &"sofa_2"], "tv": "media", "armchair": 0.2,
		"dirt_extra": [&"areia"],
	},
	&"oficina_tapetes": {
		"label": "Oficina de tapetes",  # the rug collector's washing workshop (HouseGen._workshop): white, bright, clean, a light epoxy
		# floor with a drain grid (FloorVariants, arte-pbr)
		"floors": {"sala": ["epoxi_oficina_ralo"], "fora": ["Concrete034"]},
		"wall": Color(0.97, 0.97, 0.96), "trim": Color(0.82, 0.84, 0.86), "palette": &"ceu",
		"rugs": [], "decor": [], "open_kitchen": 0.0, "sofa": [&"sofa_2"], "tv": "pequena", "armchair": 0.0,
	},
}

## Kid rooms decorate by age/gender on top of the house style (planos/casas_procedurais.md).
const KID_DECOR := {
	&"bebe": {"palette": &"menta", "rug": Color(0.98, 0.9, 0.62), "props": ["bathroom/ducky"]},
	&"menino": {"palette": &"ceu", "rug": Color(0.42, 0.62, 0.92), "props": ["bathroom/ducky"]},
	&"menina": {"palette": &"rosa", "rug": Color(0.96, 0.62, 0.78), "props": ["bathroom/ducky"]},
}


static func get_set(id: StringName) -> Dictionary:
	return SETS.get(id, SETS[DEFAULT])


## A floor id for `room_kind` ("sala", "quarto", "cozinha", "banheiro", "fora") in style `id`.
static func floor_for(id: StringName, room_kind: String, rng: RandomNumberGenerator) -> String:
	var opts: Array = get_set(id).floors.get(room_kind, ["WoodFloor051"])
	return opts[rng.randi() % opts.size()]
