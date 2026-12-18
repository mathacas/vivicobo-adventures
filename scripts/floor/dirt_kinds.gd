class_name DirtKinds
extends RefCounted
## What each kind of dirt is and which items clean it (the Metroidvania gates). Player-facing
## names are pt-BR. The scanner builds its result from here; the HUD shows "?" for items the
## player does not own yet (Zelda Notes style).

const ITEMS := {
	&"aspirador": "Aspirador",
	&"pano": "Pano",
	&"agua": "Água",
	&"desengordurante": "Sabão",
	&"cortador": "Cortador",
	&"thinner": "Thinner",
	&"cera": "Enceradeira",
	&"secador": "Secador",
	&"suspensao": "Módulo de pulo",  # upgrade: a very low hop, climbs onto rugs (Robot.hop)
}

## What the mop can carry (the L1 wheel, Robot.product): id -> [name (pt-BR), colour].
const PRODUCTS := {
	&"agua": ["Água", Color(0.45, 0.75, 1.0)],
	&"desengordurante": ["Sabão", Color(1.0, 0.68, 0.82)],  # light pink (human: green clashed with the Corredor),
	&"thinner": ["Thinner", Color(1.0, 0.55, 0.25)],
	&"cera": ["Cera", Color(1.0, 0.82, 0.35)],
	&"cortador": ["Cortador", Color(0.4, 0.95, 0.45)],  # the lawn mower: no liquid, only it mows grass
	&"secador": ["Secador", Color(1.0, 0.5, 0.42)],  # warm air: dries wet floors and soaked rugs (later: blows leaves)
}

## Each tool's two actions (human, "Rodada 18/12/2026 (tarde)"): [CIRCLE/R2 main, SQUARE second,
## main hint, second hint] (pt-BR; the hints are the wheel callout subtitles). "" = no second action.
## Robot splits SCRUB (square) by product; the wheel, hint bar and scan card read the names here.
const ACTIONS := {
	&"agua": ["Limpar", "Aspirar", "tira manchas e poeira", "puxa poeira de longe"],            # Robot.suctioning
	&"desengordurante": ["Ensaboar", "Esfregar", "tira manchas e óleo", "manchas difíceis e tapetes"],  # Robot.scrubbing
	&"cera": ["Encerar", "Polir", "passa cera no chão", "deixa espelhado"],                      # Robot.polishing
	&"cortador": ["Cortar", "Soprar", "apara a grama", "empurra folhas"],                        # Robot.blowing
	&"thinner": ["Dissolver", "Raspar", "tira tinta seca", "o que gruda"],                       # Robot.scraping (stub)
	&"secador": ["Secar", "", "seca tapetes e chão", ""],
}

## Which products lift each stain kind (mask G). Fresh paint and caked dust lift with any liquid.
const STAIN_PRODUCTS := {
	&"mancha": [&"agua", &"desengordurante", &"thinner"],
	&"oleo": [&"desengordurante"],
	&"tinta_seca": [&"thinner"],
}

const KINDS := {
	&"poeira": {"name": "Poeira", "needs": [&"aspirador"]},
	&"mancha": {"name": "Mancha", "needs": [&"pano", &"agua"]},
	&"oleo": {"name": "Mancha de óleo", "needs": [&"pano", &"desengordurante"]},
	&"grama": {"name": "Grama alta", "needs": [&"cortador"]},
	&"tinta": {"name": "Tinta fresca", "needs": [&"pano", &"agua"]},
	&"tinta_seca": {"name": "Tinta seca", "needs": [&"pano", &"thinner"]},
	&"cera": {"name": "Madeira sem cera", "needs": [&"cera"]},
	# "scrub": the product whose SQUARE action this needs; the card shows the square + that action (human)
	&"polir": {"name": "Cera sem polir", "needs": [&"cera"], "scrub": &"cera"},
	&"tapete": {"name": "Tapete sujo", "needs": [&"desengordurante", &"agua", &"secador"], "scrub": &"desengordurante"},
	&"espuma": {"name": "Enxaguar (Água)", "needs": [&"agua"]},  # rug cycle step: the foam waits for water
	&"tapete_molhado": {"name": "Secar (Secador)", "needs": [&"secador"]},  # rug cycle step: clean, still soaked
	# stuck things no liquid lifts (StuckSpot: gum, sticker, tape): Raspar alone (no thinner needed)
	&"grudado": {"name": "Chiclete e adesivo", "needs": [&"thinner"], "scrub": &"thinner"},
	# pet mess (PetMess): hair and fluff balls are vacuumed, mud paw prints are mopped
	&"pelo": {"name": "Pelo", "needs": [&"aspirador"]},
	&"bolinha": {"name": "Bolinha de pelo", "needs": [&"aspirador"]},
	&"patinha": {"name": "Patinha de lama", "needs": [&"pano", &"agua"]},
}


## The mop with `product` lifts stains of `kind`.
static func cleans(kind: StringName, product: StringName) -> bool:
	return product in STAIN_PRODUCTS.get(kind, [&"agua"])


## True for the liquids (they wet the floor); the wax and the mower are not.
static func is_liquid(product: StringName) -> bool:
	return product != &"cera" and product != &"cortador" and product != &"secador"


## The product has a tank (Robot.tanks); the mower and the dryer have none and never run out.
static func has_tank(product: StringName) -> bool:
	return product != &"cortador" and product != &"secador"


## Scan result for the HUD: {"title", "surface", "needs": [{"id", "name", "owned"}], "kind", "all_owned"}.
## kind = &"" means nothing to clean.
static func result(kind: StringName, surface: String, owned: Dictionary) -> Dictionary:
	var needs: Array = []
	var all_owned := true
	if KINDS.has(kind):
		for item: StringName in KINDS[kind]["needs"]:
			var has: bool = owned.get(item, false)
			all_owned = all_owned and has
			needs.append({"id": item, "name": ITEMS[item], "owned": has})
	return {
		"kind": kind,
		"title": KINDS[kind]["name"] if KINDS.has(kind) else "Limpinho",
		"surface": surface,
		"needs": needs,
		"all_owned": all_owned,
		"scrub": str(ACTIONS[KINDS[kind]["scrub"]][1]) if KINDS.has(kind) and KINDS[kind].has("scrub") else "",  # SQUARE action name, "" = none
		"scrub_item": KINDS[kind].get("scrub", &"") if KINDS.has(kind) else &"",  # the product whose icon the scrub row wears
	}
