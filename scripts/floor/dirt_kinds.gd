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
}

## What the mop can carry (the L1 wheel, Robot.product): id -> [name (pt-BR), colour].
const PRODUCTS := {
	&"agua": ["Água", Color(0.45, 0.75, 1.0)],
	&"desengordurante": ["Sabão", Color(1.0, 0.68, 0.82)],  # light pink (human: green clashed with the Corredor),
	&"thinner": ["Thinner", Color(1.0, 0.55, 0.25)],
	&"cera": ["Cera", Color(1.0, 0.82, 0.35)],
	&"cortador": ["Cortador", Color(0.4, 0.95, 0.45)],  # the lawn mower: no liquid, only it mows grass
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
}


## The mop with `product` lifts stains of `kind`.
static func cleans(kind: StringName, product: StringName) -> bool:
	return product in STAIN_PRODUCTS.get(kind, [&"agua"])


## True for the liquids (they wet the floor); the wax and the mower are not.
static func is_liquid(product: StringName) -> bool:
	return product != &"cera" and product != &"cortador"


## The product has a tank (Robot.tanks); the mower has none and never runs out.
static func has_tank(product: StringName) -> bool:
	return product != &"cortador"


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
	}
