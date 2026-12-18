class_name FloorVariants
extends RefCounted
## Floor variants: a new floor id = a base texture set + params (tile scale, rotation, tint, checker
## colour). Rooms use the id like any other floor (`["xadrez_diamante", "Cozinha", rect, tile_m, ...]`);
## `apply()` configures the FloorPatch. Generated pattern sets (`tools/gen/gen_pattern_floors.gd`) are
## ids with their own texture folder and need no entry in VARIANTS.
##
## VARIANTS keys: tex (texture folder), tint, rough (roughness mult), sat, scale (x the room's tile_m),
## rot (degrees, 45 = diamond), checker (tiles per repeat, 0 = off), dark (checker colour), film_max, wood.
## INFO: id -> [name (pt-BR), suggested tile_m (m), porosity] for every id below (variants and generated).

const WHITE := Color(1.08, 1.08, 1.1)
const WOODS := ["tabua_larga", "tabua_fina", "tabua_escura", "tabua_clara", "tabua_diagonal", "tabua_cinza", "parquet_escuro", "parquet_grande"]

const VARIANTS := {
	# ---- black and white kitchen checker (azulejo_xadrez) ----
	"xadrez_branco": {"tex": "cozinha_azulejo", "tint": WHITE, "rough": 0.8, "sat": 0.05},
	"xadrez_grande": {"tex": "cozinha_azulejo", "tint": WHITE, "rough": 0.8, "sat": 0.05, "scale": 2.0, "checker": 6.0, "dark": Color(0.05, 0.05, 0.06)},
	"xadrez_pequeno": {"tex": "cozinha_azulejo", "tint": WHITE, "rough": 0.8, "sat": 0.05, "scale": 0.5, "checker": 6.0, "dark": Color(0.05, 0.05, 0.06)},
	"xadrez_diamante": {"tex": "cozinha_azulejo", "tint": WHITE, "rough": 0.8, "sat": 0.05, "rot": 45.0, "checker": 6.0, "dark": Color(0.05, 0.05, 0.06)},
	"xadrez_lajota": {"tex": "lajota_granilite", "tint": Color(1, 1, 1), "rough": 1.0, "sat": 0.9, "checker": 6.0, "dark": Color(0.34, 0.24, 0.19)},
	"xadrez_bege": {"tex": "ceramica_bege", "tint": Color(1.05, 1.05, 1.05), "rough": 0.9, "sat": 0.9, "checker": 6.0, "dark": Color(0.40, 0.30, 0.22)},
	"xadrez_azul": {"tex": "banheiro_azulejo", "tint": WHITE, "rough": 0.8, "sat": 0.05, "checker": 6.0, "dark": Color(0.10, 0.20, 0.45)},
	"xadrez_vermelho": {"tex": "banheiro_azulejo", "tint": WHITE, "rough": 0.8, "sat": 0.05, "checker": 6.0, "dark": Color(0.50, 0.09, 0.10)},
	"xadrez_verde": {"tex": "banheiro_azulejo", "tint": WHITE, "rough": 0.8, "sat": 0.05, "checker": 6.0, "dark": Color(0.09, 0.32, 0.20)},
	# ---- plain tile colours and layouts (azulejo_branco family) ----
	"azulejo_azul": {"tex": "banheiro_azulejo", "tint": Color(0.78, 0.92, 1.12), "rough": 0.8, "sat": 0.0},
	"azulejo_verde": {"tex": "banheiro_azulejo", "tint": Color(0.8, 1.08, 0.92), "rough": 0.8, "sat": 0.0},
	"azulejo_rosa": {"tex": "banheiro_azulejo", "tint": Color(1.12, 0.86, 0.9), "rough": 0.8, "sat": 0.0},
	"azulejo_amarelo": {"tex": "banheiro_azulejo", "tint": Color(1.12, 1.02, 0.72), "rough": 0.8, "sat": 0.0},
	"azulejo_grande": {"tex": "banheiro_azulejo", "tint": Color(1.2, 1.2, 1.22), "rough": 0.7, "sat": 0.0, "scale": 2.5, "film_max": 0.75},
	"azulejo_diamante": {"tex": "banheiro_azulejo", "tint": Color(1.2, 1.2, 1.22), "rough": 0.8, "sat": 0.0, "rot": 45.0, "film_max": 0.75},
	# ---- wood: plank width, tone, direction ----
	"tabua_larga": {"tex": "Planks037A", "rough": 1.0, "sat": 1.12, "scale": 1.7, "wood": true},
	"tabua_fina": {"tex": "Planks037A", "rough": 1.0, "sat": 1.12, "scale": 0.6, "wood": true},
	"tabua_escura": {"tex": "WoodFloor051", "tint": Color(0.5, 0.42, 0.4), "rough": 1.0, "sat": 1.1, "wood": true},
	"tabua_clara": {"tex": "WoodFloor064", "tint": Color(1.12, 1.08, 1.0), "rough": 1.0, "sat": 1.0, "wood": true},
	"tabua_diagonal": {"tex": "WoodFloor051", "rough": 1.0, "sat": 1.12, "rot": 45.0, "wood": true},
	"tabua_cinza": {"tex": "Planks037A", "tint": Color(0.78, 0.8, 0.86), "rough": 1.0, "sat": 0.35, "wood": true},
	"parquet_escuro": {"tex": "herringbone_parquet", "tint": Color(0.55, 0.47, 0.44), "rough": 1.0, "sat": 1.1, "wood": true},
	"parquet_grande": {"tex": "herringbone_parquet", "rough": 1.0, "sat": 1.12, "scale": 1.6, "wood": true},
	# ---- concrete and carpet tones ----
	"cimento_claro": {"tex": "Concrete034", "tint": Color(0.98, 0.98, 0.99), "rough": 0.32, "sat": 0.1},
	"cimento_escuro": {"tex": "Concrete034", "tint": Color(0.48, 0.5, 0.53), "rough": 0.32, "sat": 0.1},
	"cimento_grande": {"tex": "Concrete034", "tint": Color(0.74, 0.76, 0.78), "rough": 0.32, "sat": 0.12, "scale": 1.8},
	"carpete_azul": {"tex": "Carpet016", "tint": Color(0.35, 0.6, 1.6), "rough": 1.0, "sat": 1.0},
	"carpete_vermelho": {"tex": "Carpet016", "tint": Color(1.25, 0.55, 0.55), "rough": 1.0, "sat": 1.0},
	"carpete_bege": {"tex": "Carpet016", "tint": Color(1.2, 1.08, 0.88), "rough": 1.0, "sat": 0.6},
	# ---- generated sets reused with params ----
	"porcelanato_grande": {"tex": "porcelanato_claro", "rough": 1.0, "sat": 1.0, "scale": 1.6},
	"porcelanato_diamante": {"tex": "porcelanato_claro", "rough": 1.0, "sat": 1.0, "rot": 45.0},
	"ceramica_diamante": {"tex": "ceramica_bege", "rough": 1.0, "sat": 1.0, "rot": 45.0},
	"marmore_xadrez": {"tex": "marmore_branco", "rough": 1.0, "sat": 1.0, "checker": 2.0, "dark": Color(0.06, 0.06, 0.07)},
}

## [name (pt-BR), suggested tile_m, porosity]
const INFO := {
	"xadrez_branco": ["Azulejo branco (cozinha)", 2.0, 0.1],
	"xadrez_grande": ["Xadrez grande", 2.0, 0.1],
	"xadrez_pequeno": ["Xadrez pequeno", 2.0, 0.1],
	"xadrez_diamante": ["Xadrez em losango", 2.0, 0.1],
	"xadrez_lajota": ["Xadrez de lajota", 2.0, 0.35],
	"xadrez_bege": ["Xadrez bege e marrom", 2.0, 0.3],
	"xadrez_azul": ["Xadrez azul", 2.0, 0.1],
	"xadrez_vermelho": ["Xadrez vermelho", 2.0, 0.1],
	"xadrez_verde": ["Xadrez verde", 2.0, 0.1],
	"azulejo_azul": ["Azulejo azul", 1.0, 0.1],
	"azulejo_verde": ["Azulejo verde-água", 1.0, 0.1],
	"azulejo_rosa": ["Azulejo rosa", 1.0, 0.1],
	"azulejo_amarelo": ["Azulejo amarelo", 1.0, 0.1],
	"azulejo_grande": ["Azulejo grande", 1.0, 0.1],
	"azulejo_diamante": ["Azulejo em losango", 1.0, 0.1],
	"tabua_larga": ["Tábua larga", 2.0, 0.6],
	"tabua_fina": ["Tábua fina", 2.0, 0.6],
	"tabua_escura": ["Madeira escura", 1.5, 0.55],
	"tabua_clara": ["Madeira clara", 1.5, 0.5],
	"tabua_diagonal": ["Taco na diagonal", 1.5, 0.55],
	"tabua_cinza": ["Laminado cinza", 2.0, 0.6],
	"parquet_escuro": ["Parquet escuro", 1.2, 0.55],
	"parquet_grande": ["Parquet grande", 1.2, 0.55],
	"cimento_claro": ["Cimento claro", 2.5, 0.3],
	"cimento_escuro": ["Cimento escuro", 2.5, 0.3],
	"cimento_grande": ["Cimento em placas", 2.5, 0.3],
	"carpete_azul": ["Carpete azul", 1.0, 0.95],
	"carpete_vermelho": ["Carpete vermelho", 1.0, 0.95],
	"carpete_bege": ["Carpete bege", 1.0, 0.95],
	"porcelanato_claro": ["Porcelanato claro", 1.6, 0.05],
	"porcelanato_escuro": ["Porcelanato escuro", 1.6, 0.05],
	"porcelanato_grande": ["Porcelanato grande", 1.6, 0.05],
	"porcelanato_diamante": ["Porcelanato em losango", 1.6, 0.05],
	"ladrilho_azul": ["Ladrilho hidráulico azul", 1.6, 0.3],
	"ladrilho_vermelho": ["Ladrilho hidráulico vermelho", 1.6, 0.3],
	"ladrilho_verde": ["Ladrilho hidráulico verde", 1.6, 0.3],
	"ceramica_bege": ["Cerâmica bege", 1.2, 0.2],
	"ceramica_diamante": ["Cerâmica em losango", 1.2, 0.2],
	"lajota_granilite": ["Lajota granilite", 1.2, 0.35],
	"pedra_portuguesa": ["Pedra portuguesa", 1.0, 0.6],
	"tatame_eva": ["Tatame EVA", 1.0, 0.9],
	"terracota": ["Terracota", 1.6, 0.6],
	"marmore_branco": ["Mármore branco", 2.0, 0.05],
	"marmore_preto": ["Mármore preto", 2.0, 0.05],
	"marmore_xadrez": ["Mármore xadrez", 2.0, 0.05],
	"vinilico": ["Vinílico", 1.6, 0.25],
	"epoxi_oficina": ["Epóxi de oficina", 2.4, 0.03],
	"epoxi_oficina_ralo": ["Epóxi com ralo linear", 2.4, 0.03],
	# ---- stylised CC0 photo sets (tools/gen/stylize_photo_floors.gd) ----
	"taco_foto": ["Taco (foto)", 1.6, 0.55],
	"cimento_queimado_foto": ["Cimento queimado (foto)", 2.5, 0.25],
	"terracota_foto": ["Terracota (foto)", 2.0, 0.6],
	"marmore_foto": ["Mármore (foto)", 1.6, 0.05],
	"vinil_foto": ["Vinil (foto)", 1.6, 0.25],
}


static func is_variant(id: String) -> bool:
	return VARIANTS.has(id)


static func is_wood(id: String) -> bool:
	return id in WOODS


## Configures the patch for a variant id (call after tile_m and saturation are set). No-op for other ids.
static func apply(patch: FloorPatch, id: String) -> void:
	if not VARIANTS.has(id):
		return
	var v: Dictionary = VARIANTS[id]
	patch.tex_id = v.get("tex", id)
	patch.tint = v.get("tint", Color(1, 1, 1))
	patch.rough_mult = v.get("rough", 1.0)
	patch.saturation = v.get("sat", 1.0)
	patch.tile_m *= v.get("scale", 1.0)
	patch.uv_rot_deg = v.get("rot", 0.0)
	patch.checker_n = v.get("checker", 0.0)
	patch.checker_dark = v.get("dark", patch.checker_dark)
	if v.has("film_max"):
		patch.film_max = v["film_max"]
	if v.get("wood", false):
		patch.waxable = true


## Wall tile material (Portuguese azulejo panels): world-triplanar so it fits any wall box.
## id = a folder in assets/textures/walls/ (generated by tools/gen/gen_pattern_floors.gd).
static func wall_material(id: String, metres_per_repeat := 0.8) -> StandardMaterial3D:
	var dir := "res://assets/textures/walls/" + id + "/"
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(dir + "albedo.jpg")
	m.roughness_texture = load(dir + "rough.jpg")
	m.roughness = 1.0
	m.normal_enabled = true
	m.normal_texture = load(dir + "normal.jpg")
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / metres_per_repeat
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
