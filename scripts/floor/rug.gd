class_name Rug
extends Node3D
## A rug (round or a rectangle / hallway runner) lying on the floor, RUG_H thick. Its own mask
## (Image RGBA8: R dirt, G soap, B foam, A soak), drawn by rug.gdshader. Design: docs/arquitetura.md.
## Gate: a slab on physics layer LAYER blocks the robot until it has Robot.items.suspensao (the hop upgrade: it hops on by itself).
## Cleaning cycle (each call = one brush step, amounts per call; Robot scales them by delta):
##   add_soap (MOP with Sabão) -> scrub (SQUARE: soap becomes foam) -> rinse (MOP with Água: foam leaves
##   and takes the dirt, the rug gets soaked) -> dry (Secador). Clean, no soap or foam, dry = done.
## A soaked rug slows the robot and wets its wheels (Robot reads soak_at).

signal completed(rug: Rug)
## Same moment as completed, for contract tasks (task_id = the contract rug id).
signal washed(rug: Rug)

const GROUP := &"rug"
const LAYER := 6               ## physics layer of the slab (value 32)
const RUG_H := 0.022           ## m thick
const CORNER_R := 0.1          ## m: rounded corners of a rectangular rug (outline, mask, slab, rim, shader)
const TEXELS := 64             ## mask texels per m (1.6 cm)
const FOAM_GAIN := 2.2         ## foam made per unit of soap scrubbed (foam swells)
const FOAM_CARRY := 1.5        ## dirt taken per unit of foam rinsed away
const RINSE_FOAM := 4.5        ## foam rinsed per unit of rinse (one pass clears it: human)
const FOAM_SNAP := 0.12        ## rinsed foam below this pops to 0 (no leftover bits)
const SOAP_SNAP := 0.06        ## rinsed soap below this counts as gone
const RINSE_RIM := 0.92        ## the rinse disc is full strength up to this fraction of its radius
const RINSE_SOAP := 1.0        ## leftover soap rinsed per unit of rinse (no dirt with it)
const SOAK_GAIN := 1.4         ## soak per unit of rinse
const DONE_DIRT := 0.04        ## dirt left (fraction of the start) that counts as clean
const DONE_SOAK := 0.06        ## average soak below this counts as dry
const SHADER := preload("res://assets/shaders/rug.gdshader")

@export var size := Vector2(1.4, 1.4)
## Round rug: diameter = size.x.
@export var round_rug := false
@export var base_color := Color(0.78, 0.42, 0.38)
@export var accent_color := Color(0.96, 0.86, 0.7)
@export var border_color := Color(0.42, 0.2, 0.24)
@export var dirt_seed := 1
## How dirty it starts (0..1, average).
@export var start_dirt := 0.55
## Multi-pass washing (human): 1-3 full soap + scrub + rinse + dry cycles; each pass lifts its share of
## the grime (the rinse cannot go below the pass floor), only the last one leaves it clean. More passes =
## a dirtier start (3: the pattern is hidden). See docs/arquitetura.md "Rug wash passes".
@export_range(1, 3) var wash_passes := 1
## Starts a little crooked (a few degrees, a bit off); straightens with a "pum" when its room is done
## (PropTidy room-complete hook, group tidy_on_complete).
@export var crooked := false
const CROOK_DEG := 6.0
const CROOK_OFF := Vector3(0.04, 0, 0.03)
var _aligned := Transform3D()
const PASS_START_DIRT := [0.55, 0.78, 1.0]  ## start_dirt by passes (when start_dirt is left at default)
signal pass_completed(rug: Rug, passes_done: int, passes_total: int)
var passes_done := 0
var _d0 := PackedFloat32Array()  ## start dirt per texel (the pass floors are fractions of it)
var _cur_i := 0
var _pass_dirt0 := 0.0  ## dirt when the current pass started
const PASS_DONE := 0.88  ## share of a pass's grime lifted that completes it (a missed edge is forgiven)
var _pass_just_done := false
## per texel, the furthest wash step reached THIS pass (0 none, 1 soaped, 2 scrubbed into foam, 3 foam
## rinsed off): the HUD bar parts only ever rise inside a pass (counts kept as the brush goes)
var _reach := PackedByteArray()
var _n_reach := [0, 0, 0, 0]
@export var display_name := "Tapete"
## Baked yarn (assets/textures/rugs/<name>/): trama (chunky weave), trico (chunky knit), felpudo (shag).
## Empty = auto (trama on every rug: the human picked the runner's look); "nenhum" = the old procedural fibre.
@export var fabric: StringName = &""
## Outline (ContractCatalog.RUG_SHAPES): retangular, quadrado, redondo, oval, s, nuvem, estrela. &"" = from
## round_rug (the hand-made rugs). Mask, soak, slab, binding and shader all follow it (_edge_dist).
@export var shape: StringName = &""
## Pattern (ContractCatalog.RUG_KINDS): persa, indiano, ingles, banheiro, felpudo, pano, kilim;
## &"" = the classic stripes / rings. All procedural (rug.gdshader pattern).
@export var kind: StringName = &""
## Pile height: fino, alto, fofo (&"" = the classic RUG_H). Taller pile dries slower.
@export var pile: StringName = &""
@export var accent2_color := Color(0.25, 0.42, 0.55)
@export var accent3_color := Color(0.12, 0.11, 0.1)  ## contract rugs: the dark role (outlines, details)
## The contract rug this is (Rug.make sets it from spec.id); washed carries it.
var task_id: StringName = &""

## Rug.footprint: width / depth per shape (spec.size = the long side, along local x).
const ASPECT := {&"retangular": 1.5, &"quadrado": 1.0, &"redondo": 1.0, &"oval": 1.6, &"s": 2.2, &"nuvem": 1.45, &"estrela": 1.0,
	&"serpentina": 3.5, &"zigzag": 3.2, &"zigue_zague": 3.2, &"coracao": 1.1, &"bolha": 1.25, &"quebra_cabeca": 1.0, &"corredor": 4.0}
const SHAPE_ID := {&"retangular": 0, &"quadrado": 0, &"redondo": 1, &"oval": 2, &"s": 3, &"nuvem": 4, &"estrela": 5,
	&"serpentina": 3, &"zigzag": 3, &"zigue_zague": 3, &"serpente": 3, &"coracao": 6, &"bolha": 7, &"quebra_cabeca": 8, &"corredor": 0}  ## 3 = a band around a centerline (_build_band)
## [thickness m, dry speed, shader pile_k]
const PILE := {&"fino": [0.012, 1.0, 0.0], &"alto": [0.026, 0.8, 0.6], &"fofo": [0.036, 0.65, 1.0]}
## Design per kind (rug.gdshader kind_col; planos/pesquisa_estampas_tapetes.md).
const PATTERN_ID := {&"persa": 1, &"indiano": 2, &"ingles": 3, &"banheiro": 5, &"felpudo": 6, &"pano": 7, &"kilim": 8,
	&"quadriculado": 9, &"xadrez": 10, &"geometrico": 11, &"organico": 12, &"memphis": 13, &"ondas": 14, &"estrela_cruz": 15, &"greca": 16,
	&"aneis": 20, &"losangos": 21, &"bolinhas": 22, &"listras": 23, &"ondinha": 24, &"trelica": 25, &"florzinha": 26}
## Per kind: its yarn and designed colourways, each [field, main motif, light lines, accent, dark]
## (60-30-10; the same value map per colourway, the hue rotated; fields mid-light so dirt reads, darks on
## the motifs). Rug.make picks one per rug (spec.palette, else the id).
## --- Rug composer (human, final direction): a rug = layers over tileable CC0 materials
## (assets/textures/rugs/<id>/{albedo,normal,rough,ao}.jpg, CREDITS.md there). Each material's albedo is
## recoloured by its luminance into two colours (dark -> a, light -> b), so one texture gives any colourway;
## its normal / roughness keep the pile. Layers (Rug.compose; each optional):
##   field:   {mat, a, b}            the whole rug
##   frame:   {mat, color, width}    a border band along the outline (any shape: offset along it)
##   filetes: [{color, width, inset}] 0-2 pin-lines inside the frame (inset from its inner edge)
##   corners: true / size (m)        rect rugs: a square block of the frame at each corner, biting the field
## Rug.make: spec.preset (or a kind that is a preset name) and/or the layers in the spec itself.
## Per material: tile = metres per texture repeat, rot = degrees (Carpet010's diagonal stripes run straight),
## raw = keep the texture's own colours (the plaid).
const RUG_MATERIALS := {
	&"Carpet002": {"tile": 0.6}, &"Carpet003": {"tile": 0.7}, &"Carpet005": {"tile": 0.6},
	&"Carpet006": {"tile": 0.8}, &"Carpet007": {"tile": 0.6}, &"Carpet010": {"tile": 0.9, "rot": 45.0},
	&"Carpet012": {"tile": 0.5}, &"Carpet013": {"tile": 0.5}, &"Carpet014": {"tile": 0.45},
	&"Fabric061": {"tile": 0.35}, &"Fabric080": {"tile": 0.7, "raw": true}, &"Fabric084": {"tile": 0.4},
}
const _NAVY := Color("223a63")
const _GOLD := Color("d9a93f")
const _CREAM := Color("efe6d2")
const _RED := Color("a8322d")
## Presets, simple -> elaborate. "classic" = the old procedural house look (kind + palette).
const PRESETS := {
	&"liso_creme": {"field": {"mat": &"Carpet014", "a": Color("eadfc6"), "b": Color("fbf5e8")}},
	&"liso_terracota": {"field": {"mat": &"Carpet013", "a": Color("a9553b"), "b": Color("cf7a58")}},
	&"listrado_verde": {"field": {"mat": &"Carpet010", "a": Color("4f7d58"), "b": Color("dfe8d2")}},
	&"listrado_mostarda": {"field": {"mat": &"Carpet010", "a": Color("d8a23a"), "b": Color("f4ead2")}},
	&"xadrez_azul": {"field": {"mat": &"Carpet006", "a": Color("1f3f73"), "b": Color("5f86bf")}},
	&"xadrez_rosa": {"field": {"mat": &"Carpet006", "a": Color("c9707a"), "b": Color("f4dcdc")}},
	&"bolinhas": {"field": {"mat": &"Carpet002", "a": Color("3f6fb6"), "b": Color("f3f0e8")}},
	&"grade": {"field": {"mat": &"Carpet003", "a": Color("5e7a4c"), "b": Color("efe6d2")}},
	&"xadrez_escoces": {"field": {"mat": &"Fabric080"}},
	&"moldura_azul": {"field": {"mat": &"Carpet012", "a": Color("cfd8e6"), "b": Color("eef1f5")},
		"frame": {"mat": &"Carpet012", "color": _NAVY, "width": 0.1}},
	&"moldura_filete": {"field": {"mat": &"Carpet014", "a": Color("d8cdb6"), "b": Color("f1e9d8")},
		"frame": {"mat": &"Carpet013", "color": Color("8f3a2c"), "width": 0.1},
		"filetes": [{"color": _GOLD, "width": 0.012, "inset": 0.03}]},
	&"classico_azul": {"field": {"mat": &"Carpet006", "a": Color("27497f"), "b": Color("5d84bd")},
		"frame": {"mat": &"Carpet013", "color": _RED, "width": 0.11},
		"filetes": [{"color": _GOLD, "width": 0.012, "inset": 0.025}, {"color": _CREAM, "width": 0.006, "inset": 0.06}],
		"corners": true},
	&"classico_verde": {"field": {"mat": &"Carpet005", "a": Color("2f5b48"), "b": Color("e9dfc6")},
		"frame": {"mat": &"Carpet012", "color": Color("1f3a30"), "width": 0.1},
		"filetes": [{"color": _GOLD, "width": 0.01, "inset": 0.03}], "corners": true},
	&"menu_azul": {"classic": &"aneis", "palette": 0},  # the menu's round white-and-blue rug
	&"corredor_salvia": {"classic": &"losangos", "palette": 1},  # the hallway runner
}
## The layers this rug is composed of (empty = the procedural kinds / house look).
@export var compose: Dictionary = {}
static var _mat_cache := {}

const CLASSIC_PALETTES := [  # [field, motif, border, accent2]: the house rugs' two-colour look
	[Color(1.0, 1.0, 0.97), Color(0.2, 0.4, 0.75), Color(0.16, 0.3, 0.6), Color(0.6, 0.72, 0.9)],  # white and blue (the menu rug)
	[Color(0.5, 0.62, 0.46), Color(0.96, 0.9, 0.74), Color(0.26, 0.36, 0.28), Color(0.8, 0.84, 0.68)],  # sage and cream (the hallway runner)
	[Color("c8714f"), Color("f6e7cf"), Color("7a3a2a"), Color("e9b48c")],  # terracotta
	[Color("e0b04a"), Color("fbf3de"), Color("8a6420"), Color("f1d58f")],  # mustard
	[Color("f8f5ef"), Color("c9463d"), Color("9a2f2a"), Color("eaa29c")],  # white and red
	[Color("f6e6e3"), Color("d77f7c"), Color("a5615f"), Color("eebcb8")],  # dusty pink
	[Color("6f87a8"), Color("f1e8d6"), Color("3f5478"), Color("b4c2d6")],  # slate blue
	[Color("eef6f1"), Color("5aa891"), Color("3f8572"), Color("b9dfd1")],  # mint
]
const KIND_LOOK := {
	&"aneis": {"fabric": &"", "palettes": CLASSIC_PALETTES},  # the classic family (pattern 20+): no baked yarn, like the house rugs
	&"losangos": {"fabric": &"", "palettes": CLASSIC_PALETTES},
	&"bolinhas": {"fabric": &"", "palettes": CLASSIC_PALETTES},
	&"listras": {"fabric": &"", "palettes": CLASSIC_PALETTES},
	&"ondinha": {"fabric": &"", "palettes": CLASSIC_PALETTES},
	&"trelica": {"fabric": &"", "palettes": CLASSIC_PALETTES},
	&"florzinha": {"fabric": &"", "palettes": CLASSIC_PALETTES},
	&"persa": {"fabric": &"trama", "palettes": [
		[Color("8e2a24"), Color("1e2d4a"), Color("e8dcc2"), Color("c08a2e"), Color("1e1b19")],  # madder
		[Color("e9ddc5"), Color("7e2b2b"), Color("f4ecdc"), Color("6f8466"), Color("2a2f45")],  # ivory ground (Tabriz feel)
		[Color("c27b69"), Color("5b6e8c"), Color("f0e4cf"), Color("b99a5e"), Color("3a3330")],  # faded
		[Color("263955"), Color("a3362c"), Color("e6d7b8"), Color("7a8c6e"), Color("15151c")],  # indigo ground
	]},
	&"indiano": {"fabric": &"trama", "palettes": [  # dhurrie
		[Color("f2eee4"), Color("b5452e"), Color("fbf6ec"), Color("d9752b"), Color("2b3f73")],  # Rajasthan
		[Color("f2eee4"), Color("2b3f73"), Color("fbf8f0"), Color("6f86b5"), Color("1d2b4a")],  # indigo & white
		[Color("f2e2c4"), Color("e8a8a0"), Color("f7f3ea"), Color("9cb8c9"), Color("4a4a4a")],  # pastel modern
	]},
	&"ingles": {"fabric": &"trama", "palettes": [  # tartan: field = the sett's main colour
		[Color("a71e2a"), Color("1f4d35"), Color("ede8dc"), Color("e0b53a"), Color("1a1a1a")],  # red
		[Color("ede8dc"), Color("1f4d35"), Color("f6f2ea"), Color("a71e2a"), Color("1a1a1a")],  # dress
		[Color("3f6b4a"), Color("1d2b4a"), Color("ede8dc"), Color("c9a23a"), Color("1a1a1a")],  # hunting
		[Color("3a5a8c"), Color("1f4d35"), Color("ede8dc"), Color("e0b53a"), Color("1a1a1a")],  # blue
	]},
	&"banheiro": {"fabric": &"felpudo", "palettes": [  # seigaiha
		[Color("a7dccd"), Color("5fa697"), Color("f7f4ec"), Color("f4b7bf"), Color("2f5d57")],  # seafoam
		[Color("9db6d6"), Color("3e5f8a"), Color("f2efe6"), Color("f2c14e"), Color("233a5e")],  # aizome, light
		[Color("f3d9d6"), Color("6e8ca8"), Color("fbfaf6"), Color("c98c94"), Color("3e4f66")],  # sakura bath (blue motif: soap reads)
	]},
	&"felpudo": {"fabric": &"felpudo", "palettes": [  # Beni Ourain
		[Color("efe8da"), Color("5a4636"), Color("f7f2e8"), Color("8c6e58"), Color("2e2a27")],  # classic
		[Color("e6e0d4"), Color("8c857c"), Color("f2eee6"), Color("6b655e"), Color("4a4642")],  # warm grey
		[Color("f1e9db"), Color("e5527a"), Color("f7f2ea"), Color("2f6fb5"), Color("2e2a27")],  # Azilal sunset
		[Color("efe6d8"), Color("d98b8b"), Color("f6f0e6"), Color("7fa3c7"), Color("6b4e3d")],  # Azilal soft
	]},
	&"pano": {"fabric": &"trama", "palettes": [  # chindi rag stripes
		[Color("6f8fbf"), Color("e5964c"), Color("efe3c8"), Color("c84b4f"), Color("2b3346")],  # denim scraps
		[Color("d8a23a"), Color("2f6b6b"), Color("e9dfc9"), Color("c9622f"), Color("4a3426")],  # mid-century
		[Color("e9a6b8"), Color("8fc5c0"), Color("f7f0e3"), Color("a888c7"), Color("4a4a5a")],  # pastel
	]},
	&"kilim": {"fabric": &"trama", "palettes": [
		[Color("b23a2e"), Color("243a5e"), Color("efe3cb"), Color("d9a23a"), Color("4a2335")],  # madder & indigo
		[Color("d9a23a"), Color("8a2e25"), Color("f2e8d2"), Color("5e7a4a"), Color("2c3e5c")],  # golden steppe
		[Color("c98a70"), Color("6a7a94"), Color("f1e6d1"), Color("d9b96a"), Color("4a3a40")],  # faded
	]},
	&"quadriculado": {"fabric": &"trama", "palettes": [  # gingham
		[Color("f4f0e6"), Color("c0392f"), Color("fbf8f2"), Color("e0b53a"), Color("6e1b18")],  # picnic red
		[Color("f4f2ec"), Color("3f6fb6"), Color("fbfaf6"), Color("e9a6b8"), Color("1d3d73")],  # french blue
		[Color("f6f2e4"), Color("4f8a58"), Color("fbf8ee"), Color("d9a23a"), Color("27533a")],  # garden green
		[Color("fbf5e2"), Color("d8a23a"), Color("fdfaf0"), Color("c0392f"), Color("7a5a14")],  # mustard
	]},
	&"xadrez": {"fabric": &"trama", "palettes": [  # checkerboard
		[Color("efe9dd"), Color("2b2a28"), Color("f7f3ea"), Color("c8a35a"), Color("1e1b19")],  # classic
		[Color("efe3cc"), Color("2b4a73"), Color("f7efdf"), Color("d98e5d"), Color("1d2b4a")],  # navy
		[Color("f1e2cc"), Color("b8573a"), Color("f8eedf"), Color("6e8b78"), Color("5a2a1c")],  # terracotta
		[Color("eef0e2"), Color("8ca37a"), Color("f7f6ec"), Color("d8b45c"), Color("3e4f35")],  # sage
	]},
	&"geometrico": {"fabric": &"trama", "palettes": [  # Bauhaus
		[Color("efe8da"), Color("c8452d"), Color("f7f2e8"), Color("2f5d8c"), Color("e2b33c")],  # primary muted
		[Color("f3ede3"), Color("c9705a"), Color("faf5ec"), Color("2f4f4f"), Color("e8c9a6")],  # terracotta modern
		[Color("f7f3ea"), Color("e8a8a0"), Color("fbf8f1"), Color("9cb8c9"), Color("e9d59a")],  # pastel
	]},
	&"organico": {"fabric": &"trama", "palettes": [  # suminagashi
		[Color("f3eee3"), Color("23324a"), Color("c9b79c"), Color("8e2a24"), Color("2b2b2b")],  # ink
		[Color("eef3f2"), Color("2f6b6b"), Color("9fc5c0"), Color("1d2b4a"), Color("6fa3a0")],  # sea
		[Color("f4ebdd"), Color("c9622f"), Color("e2b33c"), Color("6e4a6b"), Color("e9c6a0")],  # sunset
	]},
	&"memphis": {"fabric": &"trama", "palettes": [
		[Color("f7e7ce"), Color("ff6f59"), Color("2ec4b6"), Color("ffd23f"), Color("1a1a1a")],  # classic
		[Color("efe6dd"), Color("e07a5f"), Color("81b29a"), Color("f2cc8f"), Color("2b2b2b")],  # muted 80s
		[Color("ece4f6"), Color("ff8a3d"), Color("1f8a8a"), Color("b8a1d9"), Color("1b1b1b")],  # lilac
	]},
	&"ondas": {"fabric": &"trama", "palettes": [  # braided runner
		[Color("e6eef0"), Color("2e6fa3"), Color("f7f5ee"), Color("8fc4d6"), Color("173f63")],  # sea
		[Color("eadbc2"), Color("c0643c"), Color("f6ede0"), Color("d8a24a"), Color("5a3424")],  # dunes
		[Color("dde5d6"), Color("5f8a6a"), Color("f4f1e6"), Color("d8b45c"), Color("2f4a38")],  # sage river
	]},
	&"estrela_cruz": {"fabric": &"trama", "palettes": [  # field = the crosses
		[Color("2e7d6b"), Color("1f4e79"), Color("e8dcc2"), Color("b5452e"), Color("1e1b19")],  # Alhambra
		[Color("e2c08d"), Color("b5583a"), Color("f2e8d4"), Color("4f7a6b"), Color("2b2b2b")],  # terracotta
		[Color("f2eee4"), Color("2b4f86"), Color("9cb4d4"), Color("c8453a"), Color("1d2b4a")],  # blue-white
	]},
	&"greca": {"fabric": &"trama", "palettes": [  # inspired by Mapuche / Andean weaving
		[Color("eee8dc"), Color("9e1f24"), Color("f6f1e7"), Color("c9a24b"), Color("1c1a1a")],  # classic
		[Color("eee8dc"), Color("8a6a50"), Color("f6f1e7"), Color("9e1f24"), Color("3a2c24")],  # natural
		[Color("f0e6d2"), Color("9e1f24"), Color("f8f2e6"), Color("e2a72e"), Color("1f3a5f")],  # Andean bright
	]},
}
var _shape := 0
var _tpm := float(TEXELS)  ## mask texels per m (lower on huge rugs)
var _thick := RUG_H
var _dry_k := 1.0
var _pile_k := 0.0
var _s_pts := PackedVector2Array()  ## band centerline (local: s, serpentina, zigzag), _s_hw its half width
var _s_hw := 0.0
## Serpentina / zigzag: how many bends (2-4; Rug.make takes spec.bends, else 2-4 from the id).
@export_range(1, 6) var bends := 3
## Serpente: its centerline (local xz, centred: Rug.serpente_path) and width (m).
@export var centerline := PackedVector2Array()
@export var band_width := 0.7
## Band rugs (s, serpentina, zigzag, serpente): square ends cut across the centreline (Rug.make: spec.end
## "reto", the default) or round caps ("redondo").
@export var square_ends := true


func _blob_ph() -> Vector2:
	return Vector2(float(dirt_seed % 628) / 100.0, float(dirt_seed % 397) / 63.0)
## Thinner ruins the rug (human): a permanent bleached patch, never cleaned. Per texel 0..1 (R8 texture).
var _ruin_img: Image
var _ruin_tex: ImageTexture
var _n_ruined := 0
var _ruin_dirty := false
const RUIN_ON := 0.5  ## a texel counts as ruined from here (ruined_fraction)

var done := false
var _rim_mat: StandardMaterial3D  # the piped binding around the edge (same yarn, lighter border colour)
var _img: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
var _res := Vector2i.ZERO
var _inside := PackedByteArray()
var _n_inside := 1
var _dirty := false
## Running totals (sum over inside texels), kept in step with every brush.
var _dirt0 := 1.0
var _dirt := 0.0
var _soap := 0.0
var _foam := 0.0
var _soak := 0.0


## Width x depth (m) of the box a contract rug takes (its bounding box, centred on the rug): spec.size is
## the long side (local x) and the shape sets the other. Serpente: spec.size is the LENGTH along its curve;
## the box is the path's (serpente_path) grown by the band.
static func footprint(spec: Dictionary) -> Vector2:
	var sh := StringName(spec.get("shape", &"retangular"))
	if sh == &"serpente":
		var pts := serpente_path(spec)
		var hw := serpente_width(spec) * 0.5
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for q in pts:
			lo = lo.min(q)
			hi = hi.max(q)
		return hi - lo + Vector2(hw, hw) * 2.0
	var long := float(spec.get("size", 1.4))
	return Vector2(long, long / float(ASPECT.get(sh, 1.5)))


## Serpente runner width (m): spec.width, else a hallway runner's 0.7 m (thinner when short).
static func serpente_width(spec: Dictionary) -> float:
	return float(spec.get("width", clampf(float(spec.get("size", 10.0)) * 0.06, 0.35, 0.7)))


## The serpente's centerline (rug-local xz, centred on its box, <= BAND_MAX points, even spacing).
## spec.path (Array of Vector2, WORLD xz, house-gen's route through the free floor: any number of control
## points, smoothed as a Catmull-Rom curve) wins; else a meander with spec.bends (2-4) whose length along
## the curve is spec.size, its bends never tighter than the band allows.
static func serpente_path(spec: Dictionary) -> PackedVector2Array:
	var hw := serpente_width(spec) * 0.5
	var ctrl := PackedVector2Array()
	if spec.has("path"):
		for q in spec.path:
			ctrl.append(q)
	else:
		var length := float(spec.get("size", 10.0))
		var n := _bends_of(spec)
		var x := length * 0.45
		var a := 0.0
		for it in 40:  # widen the box until the meander that is `length` long keeps its curves soft
			var amax := x * x / (1.4 * hw * PI * PI * n * n)
			var lo := 0.0
			var hi := amax
			for k in 24:
				a = (lo + hi) * 0.5
				if _sine_len(x, a, n) < length:
					lo = a
				else:
					hi = a
			if absf(_sine_len(x, a, n) - length) < length * 0.01:
				break
			x += length * 0.05
		for i in 65:  # a cosine: the ends sit on a crest, square to the run (symmetric bends)
			var t := float(i) / 64.0
			ctrl.append(Vector2((t - 0.5) * x, a * cos(PI * n * t)))
	var dense := _catmull(ctrl, 8)
	var run := 0.0
	for i in range(1, dense.size()):
		run += dense[i].distance_to(dense[i - 1])
	# ~0.25 m chords (a giant runner stays smooth at the game camera), never fewer than a small band has
	var pts := _resample(dense, clampi(int(ceil(run / 0.25)) + 1, BAND_SMALL, BAND_MAX))
	var lo2 := Vector2.INF
	var hi2 := -Vector2.INF
	for q in pts:
		lo2 = lo2.min(q)
		hi2 = hi2.max(q)
	var c := (lo2 + hi2) * 0.5
	for i in pts.size():
		pts[i] -= c
	return pts


## World xz centre of the serpente's box when spec.path is given (make() puts the rug there).
static func _path_centre(spec: Dictionary) -> Vector2:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for q in _catmull(PackedVector2Array(spec.path), 8):
		lo = lo.min(q)
		hi = hi.max(q)
	return (lo + hi) * 0.5


## Bends of a serpentina / zigzag / serpente: spec.bends, else 2-4 from the id (footprint and make agree).
static func _bends_of(spec: Dictionary) -> int:
	if spec.has("bends"):
		return int(spec.bends)
	var seed := absi(hash(String(spec.get("id", &"")) + String(spec.get("kind", &"")))) % 100000
	return 2 + seed % 3


static func _sine_len(x: float, a: float, n: int) -> float:
	var l := 0.0
	var prev := Vector2(0, 0)
	for i in range(1, 129):
		var t := float(i) / 128.0
		var q := Vector2(t * x, a * sin(PI * n * t))
		l += q.distance_to(prev)
		prev = q
	return l


static func _catmull(c: PackedVector2Array, sub: int) -> PackedVector2Array:
	if c.size() < 3:
		return c
	var out := PackedVector2Array()
	for i in c.size() - 1:
		var p0 := c[maxi(i - 1, 0)]
		var p1 := c[i]
		var p2 := c[i + 1]
		var p3 := c[mini(i + 2, c.size() - 1)]
		for j in sub:
			var t := float(j) / sub
			out.append(0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(c[c.size() - 1])
	return out


## n points evenly spaced along a polyline.
static func _resample(src: PackedVector2Array, n: int) -> PackedVector2Array:
	var total := 0.0
	for i in src.size() - 1:
		total += src[i].distance_to(src[i + 1])
	var out := PackedVector2Array([src[0]])
	var seg := 0
	var acc := 0.0
	for k in range(1, n - 1):
		var want := total * k / (n - 1)
		while seg < src.size() - 2 and acc + src[seg].distance_to(src[seg + 1]) < want:
			acc += src[seg].distance_to(src[seg + 1])
			seg += 1
		var sl := src[seg].distance_to(src[seg + 1])
		out.append(src[seg].lerp(src[seg + 1], clampf((want - acc) / maxf(sl, 1e-6), 0.0, 1.0)))
	out.append(src[src.size() - 1])
	return out


## A contract rug ({id, kind, name, shape, pile, size, [palette], [bends], [path], [width]}:
## ContractCatalog._rug_set), not yet in the tree: the caller sets position / rotation.y and adds it
## (house-gen lays it out with footprint()). A serpente with spec.path is already placed: its position is
## the path's box centre (world xz, y 0); keep rotation 0.
static func make(spec: Dictionary) -> Rug:
	var r := Rug.new()
	r.shape = StringName(spec.get("shape", &"retangular"))
	r.kind = StringName(spec.get("kind", &""))
	r.pile = StringName(spec.get("pile", &"fino"))
	r.size = footprint(spec)
	r.round_rug = r.shape == &"redondo"
	r.task_id = StringName(spec.get("id", &""))
	if r.task_id != &"":
		r.name = String(r.task_id)
	r.display_name = ("Tapete " + str(spec.get("name", ""))).strip_edges()
	r.dirt_seed = absi(hash(String(r.task_id) + String(r.kind))) % 100000
	r.bends = _bends_of(spec)
	r.square_ends = String(spec.get("end", "reto")) != "redondo"
	if r.shape == &"serpente":
		var sp := spec.duplicate()
		sp["bends"] = r.bends
		r.centerline = serpente_path(sp)
		r.band_width = serpente_width(spec)
		if spec.has("path"):
			var c := _path_centre(spec)
			r.position = Vector3(c.x, 0.0, c.y)
	var look: Dictionary = KIND_LOOK.get(r.kind, {})
	if not look.is_empty():
		# a designed colourway (several per kind), picked per rug (spec.palette or the id)
		var pals: Array = look.palettes
		var pal: Array = pals[int(spec.get("palette", r.dirt_seed)) % pals.size()]
		r.base_color = pal[0]
		r.accent_color = pal[1]
		r.border_color = pal[2]
		r.accent2_color = pal[3]
		r.accent3_color = pal[4] if pal.size() > 4 else pal[0].darkened(0.75)
		r.fabric = look.fabric
	_apply_compose(r, spec)
	return r


## Rug.make: the composer layers from spec.preset / a preset kind, overridden by the spec's own layers.
static func _apply_compose(r: Rug, spec: Dictionary) -> void:
	var key := StringName(spec.get("preset", r.kind))
	var c: Dictionary = (PRESETS.get(key, {}) as Dictionary).duplicate(true)
	if c.has("classic"):  # an old procedural look
		r.kind = c.classic
		var pal: Array = CLASSIC_PALETTES[int(c.get("palette", 0))]
		r.base_color = pal[0]
		r.accent_color = pal[1]
		r.border_color = pal[2]
		r.accent2_color = pal[3]
		r.fabric = &""
		return
	for k in ["field", "frame", "filetes", "corners"]:
		if spec.has(k):
			c[k] = spec[k]
	if c.is_empty():
		return
	r.compose = c
	r.fabric = &"none"  # the material is the yarn
	var f: Dictionary = c.get("field", {})
	r.base_color = f.get("a", Color(0.8, 0.78, 0.72))
	r.accent_color = f.get("b", r.base_color.lightened(0.2))
	r.border_color = (c.frame as Dictionary).get("color", r.base_color) if c.has("frame") else r.base_color.darkened(0.2)


## A composer material: its textures and the blurred albedo luminance range (3rd..97th percentile, linear), cached.
static func _material(id: StringName) -> Dictionary:
	if _mat_cache.has(id):
		return _mat_cache[id]
	var d := "res://assets/textures/rugs/%s/" % id
	var out := {}
	for k in ["albedo", "normal", "rough"]:
		out[k] = load(d + k + ".jpg") if ResourceLoader.exists(d + k + ".jpg") else null
	var lo := 0.0
	var hi := 1.0
	if out.albedo:
		var img: Image = (out.albedo as Texture2D).get_image()
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		var ls := PackedFloat32Array()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		img.resize(img.get_width() / 8, img.get_height() / 8, Image.INTERPOLATE_BILINEAR)  # the shader reads mip 3
		for i in 3000:
			var c := img.get_pixel(rng.randi_range(0, img.get_width() - 1), rng.randi_range(0, img.get_height() - 1)).srgb_to_linear()  # the shader reads source_color (linear)
			ls.append(c.r * 0.299 + c.g * 0.587 + c.b * 0.114)
		ls.sort()
		lo = ls[int(ls.size() * 0.03)]
		hi = maxf(ls[int(ls.size() * 0.97)], lo + 0.02)
	out["lum"] = Vector2(lo, hi)
	_mat_cache[id] = out
	return out


## Composer layers -> shader parameters (_ready).
func _apply_compose_params() -> void:
	_mat.set_shader_parameter(&"compose_on", not compose.is_empty())
	if compose.is_empty():
		return
	var f: Dictionary = compose.get("field", {})
	var fid := StringName(f.get("mat", &"Carpet014"))
	var fm := _material(fid)
	var fdef: Dictionary = RUG_MATERIALS.get(fid, {})
	_mat.set_shader_parameter(&"f_alb", fm.albedo)
	_mat.set_shader_parameter(&"f_nrm", fm.normal)
	_mat.set_shader_parameter(&"f_rgh", fm.rough)
	_mat.set_shader_parameter(&"f_lum", fm.lum)
	_mat.set_shader_parameter(&"f_tile", float(f.get("tile", fdef.get("tile", 0.5))))
	_mat.set_shader_parameter(&"f_rot", deg_to_rad(float(fdef.get("rot", 0.0))))
	_mat.set_shader_parameter(&"f_raw", bool(fdef.get("raw", false)))
	_mat.set_shader_parameter(&"f_a", f.get("a", base_color))
	_mat.set_shader_parameter(&"f_b", f.get("b", accent_color))
	var short := minf(size.x, size.y)
	var fw := 0.0
	if compose.has("frame"):
		var fr: Dictionary = compose.frame
		var bid := StringName(fr.get("mat", fid))
		var bm := _material(bid)
		fw = minf(float(fr.get("width", 0.1)), short * 0.18)  # a narrow runner keeps a field
		_mat.set_shader_parameter(&"b_alb", bm.albedo)
		_mat.set_shader_parameter(&"b_nrm", bm.normal)
		_mat.set_shader_parameter(&"b_rgh", bm.rough)
		_mat.set_shader_parameter(&"b_lum", bm.lum)
		_mat.set_shader_parameter(&"b_tile", float((RUG_MATERIALS.get(bid, {}) as Dictionary).get("tile", 0.5)))
		_mat.set_shader_parameter(&"b_col", fr.get("color", border_color))
	_mat.set_shader_parameter(&"frame_w", fw)
	var fil: Array = compose.get("filetes", [])
	for i in 2:
		var e: Dictionary = fil[i] if i < fil.size() else {}
		_mat.set_shader_parameter(StringName("fil%d_col" % i), e.get("color", Color.WHITE))
		_mat.set_shader_parameter(StringName("fil%d_w" % i), float(e.get("width", 0.0)) * 0.5)
		_mat.set_shader_parameter(StringName("fil%d_in" % i), float(e.get("inset", 0.03)))
	var cs := 0.0
	var co: Variant = compose.get("corners", false)
	if (co is bool and co) or (co is float or co is int) and float(co) > 0.0:
		cs = float(co) if not co is bool else fw * 2.2
		cs = minf(cs, short * 0.3)
	_mat.set_shader_parameter(&"corner_s", cs if _shape == 0 and not round_rug else 0.0)


## Thickness (m) of this rug: its pile (the robot rides up by it).
func thickness() -> float:
	return _thick


static func at(tree: SceneTree, p: Vector3, margin := 0.0) -> Rug:
	for r: Rug in tree.get_nodes_in_group(GROUP):
		if r.contains(p, margin):
			return r
	return null


## Height of the walkable surface at p for floor-hugging FX (the floor-FX rule, docs/arquitetura.md):
## the floor under p (its FloorPatch, else 0) plus RUG_H where a rug lies. Pair it with the depth lift
## of assets/shaders/floor_fx.gdshaderinc, so a flat effect that spans a rug edge is never hidden by it.
static func surface_y_at(tree: SceneTree, p: Vector3) -> float:
	var y := 0.0
	for fp: FloorPatch in tree.get_nodes_in_group(FloorPatch.GROUP):
		if fp.contains(p, 0.0):
			y = fp.global_position.y
			break
	var r := at(tree, p)
	return r.global_position.y + r.thickness() if r else y


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if crooked:
		_aligned = transform
		rotation.y += deg_to_rad(CROOK_DEG)
		position += CROOK_OFF
		add_to_group(&"tidy_on_complete")
	_shape = SHAPE_ID.get(shape, 0) if shape != &"" else (1 if round_rug else 0)
	round_rug = _shape == 1
	if round_rug:
		size.y = size.x
	if PILE.has(pile):
		_thick = PILE[pile][0]
		_dry_k = PILE[pile][1]
		_pile_k = PILE[pile][2]
	if _shape == 3:
		_build_band()
	# mask density: TEXELS, lower on very big boxes (a 14 m serpente winds through ~40 m² of box) so the upload stays small
	_tpm = float(TEXELS) if size.x * size.y <= 16.0 else maxf(24.0, TEXELS * sqrt(16.0 / (size.x * size.y)))
	_res = Vector2i(maxi(int(size.x * _tpm), 4), maxi(int(size.y * _tpm), 4))
	_build_mask()
	_ruin_img = Image.create(_res.x, _res.y, false, Image.FORMAT_R8)
	_ruin_tex = ImageTexture.create_from_image(_ruin_img)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"foam_brown", _foam_tint())
	_mat.set_shader_parameter(&"mask_tex", _tex)
	_mat.set_shader_parameter(&"ruin_tex", _ruin_tex)
	_mat.set_shader_parameter(&"size_m", size)
	_mat.set_shader_parameter(&"round_rug", 1.0 if round_rug else 0.0)
	_mat.set_shader_parameter(&"shape_id", _shape)
	if _shape == 3:
		var bp := _s_pts.duplicate()
		bp.resize(BAND_MAX)
		_mat.set_shader_parameter(&"band_pts", bp)
		var bs := PackedFloat32Array()
		bs.resize(BAND_MAX)
		for i in range(1, mini(_s_pts.size(), BAND_MAX)):
			bs[i] = bs[i - 1] + _s_pts[i - 1].distance_to(_s_pts[i])
		_mat.set_shader_parameter(&"band_s", bs)
		_mat.set_shader_parameter(&"band_n", mini(_s_pts.size(), BAND_MAX))
		_mat.set_shader_parameter(&"band_hw", _s_hw)
		_mat.set_shader_parameter(&"band_sq", 1 if square_ends else 0)
	_mat.set_shader_parameter(&"blob_ph", _blob_ph())
	_mat.set_shader_parameter(&"rug_seed", float(dirt_seed % 997) / 97.0)
	_mat.set_shader_parameter(&"pattern", PATTERN_ID.get(kind, 0))
	_mat.set_shader_parameter(&"pile_k", _pile_k)
	_mat.set_shader_parameter(&"corner_r", CORNER_R)
	_mat.set_shader_parameter(&"base_col", base_color)
	_mat.set_shader_parameter(&"accent_col", accent_color)
	_mat.set_shader_parameter(&"border_col", border_color)
	_mat.set_shader_parameter(&"accent2_col", accent2_color)
	_mat.set_shader_parameter(&"accent3_col", accent3_color)
	# top: a subdivided plane (the foam rises off it in the vertex shader); capped so a 4.5 m rug stays cheap
	var top := PlaneMesh.new()
	top.size = size
	top.subdivide_width = mini(int(size.x * 56), 180)
	top.subdivide_depth = mini(int(size.y * 56), 180)
	var tm := MeshInstance3D.new()
	tm.name = "Top"
	tm.mesh = top
	tm.material_override = _mat
	tm.position.y = _thick
	tm.extra_cull_margin = 0.05
	add_child(tm)
	# the thick edge: a soft piped binding (a yarn-wrapped tube) around the outline
	_rim_mat = StandardMaterial3D.new()
	_rim_mat.albedo_color = border_color.lerp(accent_color, 0.45).lightened(0.05)
	_rim_mat.roughness = 0.95
	_rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var edge := MeshInstance3D.new()
	edge.name = "Edge"
	edge.mesh = _rim_mesh(_thick * 0.78, _thick * 0.45)
	edge.material_override = _rim_mat
	add_child(edge)
	set_fabric(fabric)
	_apply_compose_params()
	# the slab the robot bumps into (without suspension)
	var body := StaticBody3D.new()
	body.name = "Slab"
	body.collision_layer = 1 << (LAYER - 1)
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	if _shape >= 2:
		cs.shape = _slab_shape()
	elif round_rug:
		var cyl := CylinderShape3D.new()
		cyl.radius = size.x * 0.5
		cyl.height = _thick
		cs.shape = cyl
	else:
		# the rounded outline extruded (convex): the cut-off corners are not part of the slab
		var pts := PackedVector3Array()
		var cr := minf(CORNER_R, minf(size.x, size.y) * 0.5)
		var h := size * 0.5 - Vector2(cr, cr)
		for q in 4:
			var sgn := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][q] as Vector2
			for i in 5:
				var a := PI * 0.5 * (q + i / 4.0)
				var v := h * sgn + Vector2(cos(a), sin(a)) * cr
				pts.append(Vector3(v.x, -_thick * 0.5, v.y))
				pts.append(Vector3(v.x, _thick * 0.5, v.y))
		var poly := ConvexPolygonShape3D.new()
		poly.points = pts
		cs.shape = poly
	cs.position.y = _thick * 0.5
	body.add_child(cs)
	add_child(body)


func _process(_delta: float) -> void:
	if _dirty:
		_tex.update(_img)
		_dirty = false
	if _ruin_dirty:
		_ruin_tex.update(_ruin_img)
		_ruin_dirty = false


## The outline extruded into a thin slab (any shape: concave S, star, cloud), triangulated.
func _slab_shape() -> ConcavePolygonShape3D:
	var path := _outline(0.0)
	var tri := Geometry2D.triangulate_polygon(path)
	var h := _thick * 0.5
	var f := PackedVector3Array()
	for i in range(0, tri.size(), 3):
		var a := path[tri[i]]
		var b := path[tri[i + 1]]
		var c := path[tri[i + 2]]
		f.append_array([Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(c.x, h, c.y)])
		f.append_array([Vector3(a.x, -h, a.y), Vector3(c.x, -h, c.y), Vector3(b.x, -h, b.y)])
	for i in path.size():
		var a := path[i]
		var b := path[(i + 1) % path.size()]
		f.append_array([Vector3(a.x, -h, a.y), Vector3(b.x, -h, b.y), Vector3(b.x, h, b.y)])
		f.append_array([Vector3(a.x, -h, a.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y)])
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true
	s.set_faces(f)
	return s


func _build_mask() -> void:
	_img = Image.create(_res.x, _res.y, false, Image.FORMAT_RGBA8)
	_d0.resize(_res.x * _res.y)
	_d0.fill(0.0)
	wash_passes = clampi(wash_passes, 1, 3)
	var sd: float = start_dirt if wash_passes == 1 or start_dirt != 0.55 else PASS_START_DIRT[wash_passes - 1]
	_inside.resize(_res.x * _res.y)
	var noise := FastNoiseLite.new()
	noise.seed = dirt_seed
	noise.frequency = 0.05
	noise.fractal_octaves = 3
	var n := 0
	_dirt = 0.0
	# band rugs: stamp each centerline segment's capsule into the mask (only its own box of texels), not
	# every texel against every segment (a 14 m serpente stays fast)
	var band_in := PackedByteArray()
	if _shape == 3:
		band_in.resize(_res.x * _res.y)
		var hw2 := _s_hw * _s_hw
		for i in _s_pts.size() - 1:
			var a := _s_pts[i]
			var ab := _s_pts[i + 1] - a
			var ab2 := maxf(ab.dot(ab), 1e-9)
			var lo := a.min(_s_pts[i + 1]) - Vector2(_s_hw, _s_hw)
			var hi := a.max(_s_pts[i + 1]) + Vector2(_s_hw, _s_hw)
			for y in range(maxi(int((lo.y + size.y * 0.5) * _tpm), 0), mini(int((hi.y + size.y * 0.5) * _tpm) + 1, _res.y)):
				for x in range(maxi(int((lo.x + size.x * 0.5) * _tpm), 0), mini(int((hi.x + size.x * 0.5) * _tpm) + 1, _res.x)):
					var q := _px_local(x, y) - a
					var h := clampf(q.dot(ab) / ab2, 0.0, 1.0)
					if (q - ab * h).length_squared() <= hw2:
						band_in[y * _res.x + x] = 0 if square_ends and _end_cut(_px_local(x, y)) < 0.0 else 1
	for y in _res.y:
		for x in _res.x:
			var lp := _px_local(x, y)
			var ins := band_in[y * _res.x + x] == 1 if _shape == 3 else _inside_local(lp)
			_inside[y * _res.x + x] = 1 if ins else 0
			var d := 0.0
			if ins:
				n += 1
				d = clampf(sd + noise.get_noise_2d(x, y) * 0.7, 0.35, 1.0)  # grimy everywhere (human)
				_dirt += d
			_img.set_pixel(x, y, Color(d, 0, 0, 0))
			_d0[y * _res.x + x] = d
	_n_inside = maxi(n, 1)
	_reset_reach()
	_dirt0 = maxf(_dirt, 0.001)
	_pass_dirt0 = _dirt
	if _mat:
		_mat.set_shader_parameter(&"foam_brown", _foam_tint())
	_soap = 0.0
	_foam = 0.0
	_soak = 0.0
	_tex = ImageTexture.create_from_image(_img)


func _px_local(x: int, y: int) -> Vector2:
	return Vector2((x + 0.5) / _tpm - size.x * 0.5, (y + 0.5) / _tpm - size.y * 0.5)


func _inside_local(lp: Vector2) -> bool:
	return _edge_dist(lp) >= 0.0


## Square ends: signed distance to the two end cuts (< 0 = beyond an end), 1.0 away from the ends.
func _end_cut(p: Vector2) -> float:
	var n := _s_pts.size()
	var d := 1.0
	if n < 2:
		return d
	if p.distance_to(_s_pts[0]) < _s_hw * 1.5:
		d = minf(d, (p - _s_pts[0]).dot((_s_pts[1] - _s_pts[0]).normalized()))
	if p.distance_to(_s_pts[n - 1]) < _s_hw * 1.5:
		d = minf(d, (_s_pts[n - 1] - p).dot((_s_pts[n - 1] - _s_pts[n - 2]).normalized()))
	return d


## Band edge distance: the band, cut square across the centreline at both ends when square_ends.
func _band_edge(p: Vector2) -> float:
	var d := _s_hw - _band_dist(p)
	return minf(d, _end_cut(p)) if square_ends else d


## Signed distance from a local point to the rug outline (> 0 inside): a circle, or a rectangle with
## CORNER_R rounded corners (the same outline as rug.gdshader edge_dist).
## Shapes 2-5 (oval, S, cloud, star): the same functions as rug.gdshader edge_dist.
func _edge_dist(lp: Vector2) -> float:
	match _shape:
		1:
			return size.x * 0.5 - lp.length()
		2:
			return _oval_dist(lp, size * 0.5)
		3:
			return _band_edge(lp)
		4:
			return _cloud_dist(lp, size)
		5:
			return _star_dist(lp, size)
		6:
			return _heart_dist(lp, size)
		7:
			return _blob_dist(lp, size, _blob_ph())
		8:
			return _puzzle_dist(lp, size)
	var cr := minf(CORNER_R, minf(size.x, size.y) * 0.5)
	var q := Vector2(absf(lp.x), absf(lp.y)) - (size * 0.5 - Vector2(cr, cr))
	return cr - (Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0))


## Ellipse, distance by first-order correction (even border width all round).
static func _oval_dist(p: Vector2, h: Vector2) -> float:
	var k := (p / h).length()
	var g := (p / (h * h)).length()
	if g < 1e-5:
		return minf(h.x, h.y)
	return (1.0 - k) * k / g


## Band shapes (shape id 3): a band of half width _s_hw around a centerline, round ends.
##   s: one sine period; serpentina: `bends` half waves (a long curving runner, curvature kept wider than
##   the band so the inner edge never folds); zigzag: straight legs, corners filleted (radius > the band).
## The centerline goes to the shader too (band_pts, at most BAND_MAX points).
const S_SEG := 32
const S_HW := 0.3
const BAND_MAX := 128  ## a giant serpente (~30 m) keeps ~0.25 m chords; small bands use BAND_SMALL
const BAND_SMALL := 64
func _build_band() -> void:
	_s_pts.clear()
	match shape:
		&"serpente":
			_s_hw = band_width * 0.5
			_s_pts = centerline if centerline.size() >= 2 else serpente_path({"size": size.x, "bends": bends, "width": band_width})
		&"serpentina":
			# a regular wave: equal crests (cosine, the ends on a crest), resampled evenly along its length
			_s_hw = size.y * 0.27
			var xe := size.x * 0.5 - _s_hw
			var k := PI * bends / (2.0 * xe)
			var a := minf(size.y * 0.5 - _s_hw, 1.0 / (1.25 * _s_hw * k * k))
			var dense := PackedVector2Array()
			for i in 241:
				var t := -1.0 + 2.0 * i / 240.0
				dense.append(Vector2(t * xe, a * cos(PI * bends * (t + 1.0) * 0.5)))
			_s_pts = _resample(dense, BAND_SMALL)
		&"zigzag", &"zigue_zague":
			# equal legs: every corner at +-a (the ends too), each filleted the same, resampled evenly
			_s_hw = size.y * 0.24
			var xe := size.x * 0.5 - _s_hw
			var a := size.y * 0.5 - _s_hw
			var legs := bends + 1
			var raw := PackedVector2Array()
			for i in legs + 1:
				raw.append(Vector2(-xe + 2.0 * xe * i / legs, a * (1.0 if i % 2 == 0 else -1.0)))
			_s_pts = _resample(_fillet(raw, _s_hw * 1.1, 9), BAND_SMALL)
		_:
			_s_hw = size.y * S_HW
			var a := size.y * 0.5 - _s_hw
			var xe := size.x * 0.5 - _s_hw
			for i in S_SEG + 1:
				var t := -1.0 + 2.0 * i / S_SEG
				_s_pts.append(Vector2(t * xe, a * sin(PI * t)))
	# s / serpentina / zigzag: stretch along x so the outline (square ends or round caps) spans the box
	if shape != &"serpente":
		for it in 3:
			var lo := INF
			var hi := -INF
			for q: Vector2 in _outline(0.0):
				lo = minf(lo, q.x)
				hi = maxf(hi, q.x)
			var k := (size.x - 0.002) / maxf(hi - lo, 1e-4)
			for i in _s_pts.size():
				_s_pts[i].x *= k


## Round every inner corner of a polyline with an arc of radius rf (n points per arc).
static func _fillet(pts: PackedVector2Array, rf: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var p := pts[i]
		var d1 := (pts[i - 1] - p).normalized()
		var d2 := (pts[i + 1] - p).normalized()
		var half := acos(clampf(d1.dot(d2), -1.0, 1.0)) * 0.5
		var r := minf(rf, minf(pts[i - 1].distance_to(p), pts[i + 1].distance_to(p)) * 0.45 * tan(half))
		var t := r / tan(half)
		var c := p + (d1 + d2).normalized() * r / sin(half)
		var s1 := p + d1 * t
		var s2 := p + d2 * t
		var a1 := (s1 - c).angle()
		var da := wrapf((s2 - c).angle() - a1, -PI, PI)
		for j in n + 1:
			out.append(c + Vector2.from_angle(a1 + da * j / n) * r)
	out.append(pts[pts.size() - 1])
	return out


## Heart (iq's exact heart), tip toward +z, fitted to the rug.
static func _heart_dist(p: Vector2, sz: Vector2) -> float:
	var s := minf(sz.x / 1.21, sz.y / 1.1)
	var u := Vector2(absf(p.x) / s, 0.552 - p.y / s)
	var d: float
	if u.y + u.x > 1.0:
		d = (u - Vector2(0.25, 0.75)).length() - sqrt(2.0) / 4.0
	else:
		d = sqrt(minf((u - Vector2(0.0, 1.0)).length_squared(), (u - Vector2.ONE * 0.5 * maxf(u.x + u.y, 0.0)).length_squared())) * signf(u.x - u.y)
	return -d * s


## Blob: a wobbly round (two sine harmonics, phases from the rug's seed), stretched to the footprint.
static func _blob_dist(p: Vector2, sz: Vector2, ph: Vector2) -> float:
	var h := sz * 0.5
	var m := minf(h.x, h.y)
	var q := p / h * m
	var ang := q.angle()
	var rr := m * (0.86 + 0.09 * sin(3.0 * ang + ph.x) + 0.05 * sin(5.0 * ang + ph.y))
	return (rr - q.length()) * 0.85


## Puzzle piece: a rounded square, two knobs (+x, -z) and two sockets (-x, +z).
static func _puzzle_dist(p: Vector2, sz: Vector2) -> float:
	var s := minf(sz.x, sz.y) * 0.5 / 0.92  # the piece spans -0.72..1.12 s on each axis: centred in its box
	p += Vector2(0.2, -0.2) * s
	var cr := 0.14 * s
	var q := Vector2(absf(p.x), absf(p.y)) - Vector2(0.72 * s - cr, 0.72 * s - cr)
	var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - cr  # < 0 inside
	for k: Vector2 in [Vector2(0.9, 0.0), Vector2(0.0, -0.9)]:
		var dk := (p - k * s).length() - 0.22 * s
		var hh := maxf(0.08 * s - absf(d - dk), 0.0) / (0.08 * s)
		d = minf(d, dk) - hh * hh * 0.08 * s * 0.25
	for k: Vector2 in [Vector2(-0.6, 0.0), Vector2(0.0, 0.6)]:
		var dk := -((p - k * s).length() - 0.2 * s)
		var hh := maxf(0.06 * s - absf(d - dk), 0.0) / (0.06 * s)
		d = maxf(d, dk) + hh * hh * 0.06 * s * 0.25
	return -d


## Distance to the band centerline. The band centerlines run monotonically along x, so only the
## segments within reach of p.x are tested (a 4.5 m runner's mask builds fast); far away = clamped.
func _band_dist(p: Vector2) -> float:
	var reach := _s_hw + 0.1
	var best := reach + 0.01  # nothing within reach: clearly outside
	for i in _s_pts.size() - 1:
		var a := _s_pts[i]
		var b := _s_pts[i + 1]
		if minf(a.x, b.x) > p.x + reach or maxf(a.x, b.x) < p.x - reach or minf(a.y, b.y) > p.y + reach or maxf(a.y, b.y) < p.y - reach:
			continue  # segment box out of reach (the serpente winds any way)
		var ab := b - a
		var h := clampf((p - a).dot(ab) / ab.dot(ab), 0.0, 1.0)
		best = minf(best, (p - a - ab * h).length())
	return best


static func _polyline_dist(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var h := clampf((p - a).dot(ab) / ab.dot(ab), 0.0, 1.0)
		best = minf(best, (p - a - ab * h).length())
	return best


## Cloud: puffs (x, y, r) in a 1.45 x 1 box, smooth union, scaled uniformly to the rug.
const CLOUD := [Vector3(-0.42, 0.12, 0.28), Vector3(0.42, 0.12, 0.28), Vector3(-0.15, -0.08, 0.36), Vector3(0.2, -0.12, 0.32), Vector3(0.0, 0.15, 0.33)]
static func _cloud_dist(p: Vector2, sz: Vector2) -> float:
	var s := minf(sz.x / 1.45, sz.y)
	var u := p / s
	var d := 1e9
	for c: Vector3 in CLOUD:
		var di := (u - Vector2(c.x, c.y)).length() - c.z
		var h := maxf(0.1 - absf(d - di), 0.0) / 0.1
		d = minf(d, di) - h * h * 0.1 * 0.25
	return -d * s


## Five-point star (rounded tips), pointing to -z.
static func _star_dist(p: Vector2, sz: Vector2) -> float:
	var r := minf(sz.x, sz.y) * 0.5
	var rr := r * 0.12
	return -(_sd_star5(p, r - rr, 0.55) - rr)


static func _sd_star5(p: Vector2, r: float, rf: float) -> float:
	var k1 := Vector2(0.809016994375, -0.587785252292)
	var k2 := Vector2(-k1.x, k1.y)
	p.x = absf(p.x)
	p -= 2.0 * maxf(k1.dot(p), 0.0) * k1
	p -= 2.0 * maxf(k2.dot(p), 0.0) * k2
	p.x = absf(p.x)
	p.y -= r
	var ba := rf * Vector2(-k1.y, k1.x) - Vector2(0, 1)
	var h := clampf(p.dot(ba) / ba.dot(ba), 0.0, r)
	return (p - ba * h).length() * signf(p.y * ba.x - p.x * ba.y)


## Closed outline (local xz) where the edge distance = inset: the binding path, the slab polygon.
func _outline(inset: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	match _shape:
		0:
			var h := size * 0.5 - Vector2(inset, inset)
			var cr := maxf(minf(CORNER_R, minf(size.x, size.y) * 0.5) - inset, 0.005)
			var cs := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
			for q in 4:
				var c: Vector2 = (h - Vector2(cr, cr)) * (cs[q] as Vector2)
				for i in 9:
					var a := PI * 0.5 * (q + i / 8.0)
					path.append(c + Vector2(cos(a), sin(a)) * cr)
		1:
			var rr := size.x * 0.5 - inset
			for i in 128:
				path.append(Vector2.from_angle(TAU * i / 128.0) * rr)
		3:
			# offset the centerline both sides, round caps at the ends
			var off := _s_hw - inset
			var n := _s_pts.size()
			var nrm := PackedVector2Array()
			for i in n:
				var t := (_s_pts[mini(i + 1, n - 1)] - _s_pts[maxi(i - 1, 0)]).normalized()
				nrm.append(Vector2(-t.y, t.x))
			# square ends: the end points pulled in along the run by the inset, no caps
			var t0 := (_s_pts[1] - _s_pts[0]).normalized() * inset if square_ends else Vector2.ZERO
			var t1 := (_s_pts[n - 1] - _s_pts[n - 2]).normalized() * inset if square_ends else Vector2.ZERO
			for i in n:
				path.append(_s_pts[i] + nrm[i] * off + (t0 if i == 0 else (-t1 if i == n - 1 else Vector2.ZERO)))
			if not square_ends:
				for j in range(1, 10):
					path.append(_s_pts[n - 1] + nrm[n - 1].rotated(-PI * j / 10.0) * off)
			for i in range(n - 1, -1, -1):
				path.append(_s_pts[i] - nrm[i] * off + (t0 if i == 0 else (-t1 if i == n - 1 else Vector2.ZERO)))
			if not square_ends:
				for j in range(1, 10):
					path.append(_s_pts[0] - nrm[0].rotated(-PI * j / 10.0) * off)
		_:
			# star-shaped about the centre: walk in from outside along rays, then bisect
			var r0 := size.length() * 0.5 + 0.02
			for i in 192:
				var dir := Vector2.from_angle(TAU * i / 192.0)
				var r := r0
				while r > 0.0 and _edge_dist(dir * r) < inset:
					r -= 0.01
				var lo := maxf(r, 0.0)
				var hi := r + 0.01
				for k in 10:
					var mid := (lo + hi) * 0.5
					if _edge_dist(dir * mid) >= inset:
						lo = mid
					else:
						hi = mid
				path.append(dir * lo)
	return path


## The point (world) is on the rug (grown by margin m).
func contains(p: Vector3, margin := 0.0) -> bool:
	var l := to_local(p)
	return _edge_dist(Vector2(l.x, l.z)) >= -margin


## Mask under a world point: r dirt, g soap, b foam, a soak (all 0 off the rug).
func sample(p: Vector3) -> Color:
	var l := to_local(p)
	var x := int((l.x + size.x * 0.5) * _tpm)
	var y := int((l.z + size.y * 0.5) * _tpm)
	if x < 0 or y < 0 or x >= _res.x or y >= _res.y or _inside[y * _res.x + x] == 0:
		return Color(0, 0, 0, 0)
	return _img.get_pixel(x, y)


func soak_at(p: Vector3) -> float:
	return sample(p).a


## 0..1 of the starting dirt gone (1 once done).
func clean_fraction() -> float:
	return 1.0 if done else clampf(1.0 - _dirt / _dirt0, 0.0, 0.99)


## Totals for tests and the HUD: {dirt (0..1 of start), soap, foam, soak (averages 0..1)}.
func stats() -> Dictionary:
	return {"dirt": _dirt / _dirt0, "soap": _soap / _n_inside, "foam": _foam / _n_inside, "soak": _soak / _n_inside}


## MOP with Sabão: soap soaks in (drawn as dots).
func add_soap(p: Vector3, radius: float, amount: float) -> void:
	_brush(p, radius, func(c: Color, k: float) -> Color:
		c.g = minf(c.g + amount * k, 1.0)
		return c)


## SQUARE: soap turns into foam (it swells). Returns how much foam was made.
func scrub(p: Vector3, radius: float, amount: float) -> float:
	var f0 := _foam
	_brush(p, radius, func(c: Color, k: float) -> Color:
		var s := minf(c.g, amount * k)
		c.g -= s
		c.b = minf(c.b + s * FOAM_GAIN, 1.0)
		return c)
	return maxf(_foam - f0, 0.0)


## MOP with Água: foam washes off (taking dirt with it) and the rug soaks. Full strength across the
## disc (a crisp rinse, no half-rinsed rim); small foam and soap bits snap to 0. Returns foam removed.
func rinse(p: Vector3, radius: float, amount: float) -> float:
	var f0 := _foam
	_brush(p, radius, func(c: Color, k: float) -> Color:
		var rf := minf(c.b, amount * k * RINSE_FOAM)
		c.b -= rf
		if k > 0.2 and c.b < FOAM_SNAP:
			rf += c.b
			c.b = 0.0
		c.r = maxf(c.r - rf * FOAM_CARRY, minf(c.r, _d0[_cur_i] * _floor_k()))  # a pass lifts only its share (never adds dirt)
		c.g = maxf(c.g - amount * k * RINSE_SOAP, 0.0)
		if k > 0.2 and c.g < SOAP_SNAP:
			c.g = 0.0
		c.a = minf(c.a + amount * k * SOAK_GAIN, 1.0)
		return c, RINSE_RIM, true)
	return maxf(f0 - _foam, 0.0)


## Secador: the rug dries.
func dry(p: Vector3, radius: float, amount: float, rim := 0.82) -> void:
	_brush(p, radius, func(c: Color, k: float) -> Color:
		c.a = maxf(c.a - amount * _dry_k * k, 0.0)  # tall pile dries slower (Rug.PILE)
		return c, rim, true)  # the whole footprint, a small soft rim (human)


## Thinner on a rug (human rule: thinner ruins carpet and rugs): a permanent bleached patch, even on a
## washed rug; nothing cleans it. amount per call (Robot scales it by delta).
func ruin(p: Vector3, radius: float, amount: float) -> void:
	if not contains(p, radius) or amount <= 0.0:
		return
	var l := to_local(p)
	var cx := (l.x + size.x * 0.5) * _tpm
	var cy := (l.z + size.y * 0.5) * _tpm
	var r := maxf(radius * _tpm, 1.0)
	for y in range(maxi(int(cy - r), 0), mini(int(cy + r) + 1, _res.y)):
		for x in range(maxi(int(cx - r), 0), mini(int(cx + r) + 1, _res.x)):
			if _inside[y * _res.x + x] == 0:
				continue
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / r
			if d > 1.0:
				continue
			var v0 := _ruin_img.get_pixel(x, y).r
			var v1 := minf(v0 + amount * (1.0 - smoothstep(0.7, 1.0, d)), 1.0)
			if v1 <= v0:
				continue
			_ruin_img.set_pixel(x, y, Color(v1, 0, 0))
			if v0 < RUIN_ON and v1 >= RUIN_ON:
				_n_ruined += 1
			_ruin_dirty = true


## Share of the rug bleached by thinner (0..1), for the room ledger's penalty (permanent).
func ruined_fraction() -> float:
	return float(_n_ruined) / float(_n_inside)


## Apply fn(color, k) to every rug texel in a soft disc (k = 1 inside, soft rim); keeps the totals.
## allow_done: water and the dryer still act on a finished rug (human: wet it and dry it again for fun,
## no progress lost: it only gets dark and dries back).
func _brush(p: Vector3, radius: float, fn: Callable, rim := 0.75, allow_done := false) -> void:
	if (done and not allow_done) or not contains(p, radius):
		return
	var l := to_local(p)
	var cx := (l.x + size.x * 0.5) * _tpm
	var cy := (l.z + size.y * 0.5) * _tpm
	var r := maxf(radius * _tpm, 1.0)
	for y in range(maxi(int(cy - r), 0), mini(int(cy + r) + 1, _res.y)):
		for x in range(maxi(int(cx - r), 0), mini(int(cx + r) + 1, _res.x)):
			if _inside[y * _res.x + x] == 0:
				continue
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / r
			if d > 1.0:
				continue
			var k := 1.0 - smoothstep(rim, 1.0, d)
			var c0 := _img.get_pixel(x, y)
			_cur_i = y * _res.x + x  # (rinse reads this texel's pass floor)
			var c1: Color = fn.call(c0, k)
			_img.set_pixel(x, y, c1)
			var q := _img.get_pixel(x, y)  # 8-bit: count what was really stored
			_dirt += q.r - c0.r
			_soap += q.g - c0.g
			_foam += q.b - c0.b
			_soak += q.a - c0.a
			_step(y * _res.x + x, q)
	_dirty = true
	_try_complete()


func _try_complete() -> void:
	if done:
		return
	if _soap / _n_inside > 0.01 or _foam / _n_inside > 0.01:
		return  # still washing (soap or foam on it)
	if passes_done + 1 < wash_passes:
		# a non-final pass completes right after its rinse (wet is fine): most of its share lifted
		if wash_state().in_pass < PASS_DONE:
			return
		# stragglers (a missed edge, the brush rim) drop to this pass's floor: what you see is the value
		var fl := _floor_k()
		for i in _d0.size():
			if _inside[i] == 1:
				var x := i % _res.x
				var y := i / _res.x
				var c := _img.get_pixel(x, y)
				if c.r > _d0[i] * fl:
					c.r = _d0[i] * fl
					_img.set_pixel(x, y, c)
		_recount()
		passes_done += 1
		_pass_dirt0 = _dirt
		_pass_just_done = true
		_reset_reach()
		_mat.set_shader_parameter(&"foam_brown", _foam_tint())
		RobotSpeech.say("Etapa completa! Mais uma lavagem.")
		pass_completed.emit(self, passes_done, wash_passes)
		return
	# the last pass: clean and dry
	if not _last_pass_clean() or _soak / _n_inside > DONE_SOAK:
		return
	passes_done = wash_passes
	done = true
	_img.fill(Color(0, 0, 0, 0))
	_dirt = 0.0
	_soap = 0.0
	_foam = 0.0
	_soak = 0.0
	_dirty = true
	var s := CleanSparkles.new()
	s.area = size
	s.floor_mat = _mat
	s.position.y = _thick
	add_child(s)
	completed.emit(self)
	washed.emit(self)


## Test / render helper: set the whole rug to one state (r dirt, g soap, b foam, a soak).
func fill_state(c: Color) -> void:
	for y in _res.y:
		for x in _res.x:
			if _inside[y * _res.x + x] == 1:
				var o := _img.get_pixel(x, y)
				_img.set_pixel(x, y, Color(o.r if c.r < 0.0 else c.r, o.g if c.g < 0.0 else c.g, o.b if c.b < 0.0 else c.b, o.a if c.a < 0.0 else c.a))
	_recount()
	_dirty = true


func _recount() -> void:
	_dirt = 0.0
	_soap = 0.0
	_foam = 0.0
	_soak = 0.0
	for y in _res.y:
		for x in _res.x:
			if _inside[y * _res.x + x] == 1:
				var c := _img.get_pixel(x, y)
				_dirt += c.r
				_soap += c.g
				_foam += c.b
				_soak += c.a


## Texels with foam above `t` (tests: a full rinse pass must leave none).
func foam_texels_above(t: float) -> int:
	var n := 0
	for y in _res.y:
		for x in _res.x:
			if _inside[y * _res.x + x] == 1 and _img.get_pixel(x, y).b > t:
				n += 1
	return n


## Fabric tile (metres) per baked yarn: one repeat of the texture on the rug.
const FABRIC_TILE := {&"trama": 0.28, &"trico": 0.30, &"felpudo": 0.35}
const RIM_TILE := 0.07  ## m of binding per texture repeat (the weave reads as whipped stitches)


func set_fabric(f: StringName) -> void:
	fabric = f
	if not _mat:
		return
	var k := f if f != &"" else &"trama"
	if not FABRIC_TILE.has(k):
		_mat.set_shader_parameter(&"fabric_on", 0.0)
		if _rim_mat:
			_rim_mat.albedo_texture = null
			_rim_mat.normal_enabled = false
			_rim_mat.roughness_texture = null
		return
	var d := "res://assets/textures/rugs/%s/" % k
	var alb: Texture2D = load(d + "albedo.png")
	var nrm: Texture2D = load(d + "normal.png")
	var rgh: Texture2D = load(d + "rough.png")
	_mat.set_shader_parameter(&"fabric_on", 1.0)
	_mat.set_shader_parameter(&"fabric_tile", FABRIC_TILE[k])
	_mat.set_shader_parameter(&"fab_albedo", alb)
	_mat.set_shader_parameter(&"fab_normal", nrm)
	_mat.set_shader_parameter(&"fab_rough", rgh)
	_mat.set_shader_parameter(&"fab_ao", load(d + "ao.png"))
	if _rim_mat:
		_rim_mat.albedo_texture = alb
		_rim_mat.normal_enabled = true
		_rim_mat.normal_texture = nrm
		_rim_mat.normal_scale = 0.8
		_rim_mat.roughness_texture = rgh
		_rim_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## The binding around the rug: a slightly flattened tube of radius r swept along the outline (circle,
## or a rectangle with rounded corners), its centre `inset` inside the edge so it caps the top's rim.
## UV.x runs along the outline (RIM_TILE m per repeat) and leans with the angle around the tube, so
## the weave wraps it like stitching; UV.y goes around.
func _rim_mesh(r: float, inset: float) -> ArrayMesh:
	const M := 12  # around the tube
	var path := _outline(inset)
	var n := path.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in n + 1:
		var p := path[i % n]
		if i > 0:
			along += p.distance_to(path[i - 1])
		var t := (path[(i + 1) % n] - path[(i - 1 + n) % n]).normalized()
		var o := Vector2(t.y, -t.x)
		if _edge_dist(p + o * 0.004) > _edge_dist(p - o * 0.004):
			o = -o  # outward = toward the edge (any shape, concave too)
		for j in M + 1:
			var th := TAU * j / M
			var ct := cos(th)
			var s := sin(th)
			st.set_normal(Vector3(o.x * ct, s / 0.85, o.y * ct).normalized())
			st.set_uv(Vector2(along / RIM_TILE + float(j) / M * 0.5, float(j) / M))
			st.add_vertex(Vector3(p.x + o.x * ct * r, _thick * 0.5 + s * r * 0.85, p.y + o.y * ct * r))
	for i in n:
		for j in M:
			var a := i * (M + 1) + j
			var b := a + M + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b + 1)
	st.generate_tangents()
	return st.commit()


## The grime fraction (of each texel's start) the current pass cannot rinse below (0 on the last pass).
func _floor_k() -> float:
	return 1.0 - float(passes_done + 1) / float(wash_passes)


## Wash passes for the HUD (ticks between passes on the rug bar) and hints:
## {total, done, in_pass 0..1 (grime lifted of this pass's share)}.
func wash_state() -> Dictionary:
	var share := _pass_dirt0 - _floor_k() * _dirt0
	var in_pass := 1.0 if done else clampf((_pass_dirt0 - _dirt) / maxf(share, 0.001), 0.0, 1.0)
	return {"total": wash_passes, "done": passes_done, "in_pass": in_pass}


## Room done (PropTidy hook): the crooked rug straightens with a "pum" (Disney): a small anticipation
## twist the wrong way, a snap to aligned with an overshoot, a settle, and a little dust puff.
func on_room_complete() -> void:
	if not crooked:
		return
	var yaw0 := rotation.y
	var yaw1 := _aligned.basis.get_euler().y
	var tw := create_tween()
	# anticipation: a touch further crooked
	tw.tween_property(self, ^"rotation:y", yaw0 + (yaw0 - yaw1) * 0.25, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# the snap, overshooting, then it settles
	tw.tween_property(self, ^"rotation:y", yaw1, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, ^"position", _aligned.origin, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_dust_puff)
	crooked = false


func _dust_puff() -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.emitting = false
	puff.amount = 18
	puff.lifetime = 0.6
	puff.explosiveness = 0.95
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(size.x * 0.5, 0.005, size.y * 0.5)
	puff.direction = Vector3.UP
	puff.spread = 70.0
	puff.initial_velocity_min = 0.15
	puff.initial_velocity_max = 0.35
	puff.gravity = Vector3(0, -0.2, 0)
	puff.damping_min = 0.8
	puff.damping_max = 1.2
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.0))
	puff.scale_amount_curve = sc
	var m := SphereMesh.new()
	m.radius = 0.02
	m.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.8, 0.72, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	puff.mesh = m
	puff.position.y = _thick + 0.01
	add_child(puff)
	puff.emitting = true
	get_tree().create_timer(1.2).timeout.connect(puff.queue_free)


## What the robot says when the foam is rinsed off this rug (the step logic follows the grime left):
## "" if a pass just completed (the rug already spoke), dry it on the last pass when clean, else scrub more.
func rinse_hint() -> String:
	if _pass_just_done:
		_pass_just_done = false
		return ""
	if done:
		return ""
	if passes_done + 1 >= wash_passes and _last_pass_clean():
		return "Espuma fora! Agora secar."
	return "Ainda encardido… esfregar mais."


## The last pass has lifted its grime (the same forgiveness as a pass: a missed edge is fine).
func _last_pass_clean() -> bool:
	return _dirt / _dirt0 <= DONE_DIRT or wash_state().in_pass >= PASS_DONE


## Tests / debug: back to the start (grimy, dry, no pass done).
func reset_dirt() -> void:
	done = false
	passes_done = 0
	_reset_reach()
	_pass_just_done = false
	_build_mask()
	_mat.set_shader_parameter(&"foam_brown", _foam_tint())
	_dirty = true


## The current washing step, for the HUD (read-only): encardido (needs soap), ensaboado (soap in it:
## scrub), enxaguar (foam: rinse with Água), molhado (rinsed between passes: next wash), secar (the
## last pass is clean, only wet), limpo (done).
func stage() -> StringName:
	if done:
		return &"limpo"
	if _foam / _n_inside > 0.01:
		return &"enxaguar"
	if _soap / _n_inside > 0.01:
		return &"ensaboado"
	var wet := _soak / _n_inside > DONE_SOAK
	if wet and passes_done + 1 >= wash_passes and _last_pass_clean():
		return &"secar"
	return &"molhado" if wet else &"encardido"


## The current pass's step progress, for the HUD bar (read-only, cheap: the coverage is recounted only
## after the mask changed): {soap 0..1 share of the rug soaped (soap or foam in it), scrub 0..1 share of
## the soaped area worked into foam, lifted 0..1 grime lifted of this pass's share (= wash_state
## in_pass: the rinse carries it off), rinse 0..1 foam rinsed of the most foam this pass, passes_done,
## passes_total}.
func step_progress() -> Dictionary:
	if done:
		return {"soap": 1.0, "scrub": 1.0, "lifted": 1.0, "rinse": 1.0, "passes_done": wash_passes, "passes_total": wash_passes}
	var soaped: int = _n_reach[1] + _n_reach[2] + _n_reach[3]
	var scrubbed: int = _n_reach[2] + _n_reach[3]
	return {"soap": float(soaped) / _n_inside, "scrub": float(scrubbed) / maxf(soaped, 1.0),
		"rinse": float(_n_reach[3]) / maxf(scrubbed, 1.0), "lifted": wash_state().in_pass,
		"passes_done": passes_done, "passes_total": wash_passes}


## Advance texel i's step for this pass from its stored colour (never goes back inside a pass).
func _step(i: int, q: Color) -> void:
	var s := _reach[i]
	var n := s
	if n == 0 and (q.g > 0.05 or q.b > 0.05):
		n = 1
	if n == 1 and q.b > 0.05:
		n = 2
	if n == 2 and q.b < 0.02:
		n = 3
	if n != s:
		_reach[i] = n
		_n_reach[s] -= 1
		_n_reach[n] += 1


func _reset_reach() -> void:
	_reach.resize(_res.x * _res.y)
	_reach.fill(0)
	_n_reach = [_n_inside, 0, 0, 0]


## The HUD bar's per-pass fill (ui-hud-scan): {soap share of the rug soaped, scrub share of the soaped
## area worked into foam, rinse foam rinsed of the most foam this pass}, all 0..1 (see step_progress).
func pass_progress() -> Dictionary:
	var s := step_progress()
	return {"soap": s.soap, "scrub": s.scrub, "rinse": s.rinse}


## Foam colour by how dirty the rug still is (human), i.e. the wash passes left: 1 left (nearly clean, the
## last pass or a 1-pass rug) foams clean bright white, 2 left a light yellowish brown, 3 left deep grimy brown.
const FOAM_TINT_BY_LEFT := [0.0, 1.0, 2.0]  ## rug.gdshader foam_brown: white, light yellowish brown, deep grimy brown


func _foam_tint() -> float:
	var left := clampi(wash_passes - passes_done, 1, 3)
	return FOAM_TINT_BY_LEFT[left - 1]


## Mean soak still in the rug (0..1 over the inside texels), for the HUD drying bar: it falls to ~0 as the
## rug dries (the rug counts as dry below DONE_SOAK). Read-only, cheap (a running sum).
func dry_fraction_left() -> float:
	return maxf(_soak / _n_inside, 0.0)
