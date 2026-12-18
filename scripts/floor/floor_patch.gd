class_name FloorPatch
extends MeshInstance3D
## A rectangle of cleanable floor (centered on this node, lying on its XZ plane, no rotation).
## Holds the dirt mask (Image RGBAF: R dust, G stain, B wet time) and feeds floor_clean.gdshader.
## The robot calls `clean()`; anything can call `sample()` to read the floor under a point.
## Times are passed in explicitly (`now`, seconds of FloorPatch.clock()) so tests can drive them.

const SHADER := preload("res://assets/shaders/floor_clean.gdshader")
const FLOORS_DIR := "res://assets/textures/floors/"
const GRIME := "res://assets/textures/floors/Ground037/albedo.jpg"
const NEVER_WET := -1000.0
## B <= CAKED_BASE marks caked dust: amount = (CAKED_BASE - B) / 1000. Wetting writes a time into B,
## which removes it in one pass; the floor never reads it as wet (B < -100).
const CAKED_BASE := -1500.0
## Standing water (puddle, human: "molhado encharcado"): B in [PUDDLE_BASE - PUDDLE_SPAN, PUDDLE_BASE),
## depth = (PUDDLE_BASE - B) / PUDDLE_SPAN. Always wet until the vacuum drinks it; then it is damp
## (B = now) and dries like a mopped spot. What is drunk goes to the robot tank (absorbed).
const PUDDLE_BASE := -1100.0
const PUDDLE_SPAN := 300.0
const PUDDLE_DRINK := 0.7  ## depth drunk per unit of vacuum (one pass over it dries it)
const GROUP := &"floor_patch"
## Seconds for a fully wet spot to dry (shared with floor_clean.gdshader).
const DRY_SECONDS := 12.0  # human: 9 s too fast, 16 s too slow
## wipe_dry: floor wetted at least this fraction of DRY_SECONDS ago is wiped dry by the passing robot
const WIPE_MIN_AGE := 0.5
## Which liquid last wetted each wet-mask texel (0 = water, 1 = soap / degreaser / thinner): wipe_dry
## dries water only. Same layout as the mask (y * res.x + x).
var _wet_liquid := PackedByteArray()

## Folder name under assets/textures/floors (CREDITS.md lists them).
@export var material_id := "WoodFloor051"
## Texture set folder when the look reuses another floor's textures (empty = material_id).
@export var tex_id := ""
## Colour multiplier and roughness multiplier (e.g. burnt cement: grey, glossy).
@export var tint := Color.WHITE
@export var rough_mult := 1.0
## Checkerboard tiles (tiles per texture repeat, 0 = off) and the dark tile colour.
## How much of a mirror the wet film becomes (see floor_clean.gdshader film_max).
@export var film_max := 1.0
@export var checker_n := 0.0
@export var checker_dark := Color(0.05, 0.05, 0.06)
## Shown on the label and the HUD (pt-BR, player-facing).
@export var display_name := ""
## The bigger space this floor belongs to ("Casa", "Área externa"): the HUD shows its % with this
## room indented under it. Empty: one space for the whole level.
@export var area := ""
## Emitted once when the patch reaches 100% (shine sweep + sparkles already started).
signal completed(patch: FloorPatch)
## A waxable floor got fully waxed (after it was clean).
signal waxed_done(patch: FloorPatch)
var done := false
@export var size := Vector2(2.0, 2.0)
## The floor texture repeats every tile_m meters.
@export var tile_m := 1.5
## The floor pattern rotated (degrees, about the world origin): 45 = diamond layout.
@export var uv_rot_deg := 0.0
## Mask texels per meter (64 = 1.6 cm).
@export var texels_per_m := 128  # sharp cleaned path edges (1 texel = 8 mm)
const CLEAN_SNAP := 0.08  ## leftover dirt below this is wiped when brushed
## A scrubbed stain snaps clean below this (human: faint rings of dots stayed after mopping a splat;
## hidden while the floor was wet, they showed again once it dried).
const STAIN_SNAP := 0.2
const REACH_SPILL := 0.02  ## m: unreachable dirt is wiped only right at the brush rim (human: 22 cm cleaned under boxes before touching them); the rest goes when the patch completes
const UNDER_WET := 1.0  ## x brush radius: the wet disc just continues under props/walls (no wider band: it read as a stripe, human)
var _unreach := PackedByteArray()  ## 1 = the robot can never drive here (clear_unreachable)
var _wipe_row := -1  ## next mask row to wipe after completing (-1 = idle)
var _check_at := 0  ## next clump check (ms)
var _place_ok := Callable()  ## stain placement test (world xz -> bool) while clear_unreachable_with rebuilds
var _moved := false
const WIPE_FADE := 0.2  ## m: dust fades back in around a no-dirt rect (the dock)
## Speed multiplier for the robot driving on it (carpet and grass slow it down).
@export var speed_mult := 1.0
@export var dirt_seed := 1
@export var stain_count := 3
## Wet look: 0 = sealed (glazed tile), 1 = very porous (carpet, raw concrete).
@export_range(0.0, 1.0) var porosity := 0.5
## Cozy grade of the scanned texture.
@export var albedo_gain := 1.0
@export var saturation := 1.0
@export var normal_depth := 1.0
## Grass patch: blades grow from mask A (height 0..1); the robot mows them down to GRASS_CUT.
@export var grass := false
## false = no dust here (dirt/terra floors: dust on soil makes no sense, human)
@export var dusty := true
## Tyre marks (two dragged tread bands) instead of one of the stains: concrete floors (human).
@export var tire_marks := false
## The car tyre marks are one manoeuvre in world space over this area (xz, m; every tyre floor of the
## garage: no seam), entering through tire_door (a point on its edge; INF = the middle of its +z side).
@export var tire_area := Rect2()
@export var tire_door := Vector2.INF
## One of the stains is fresh paint (A channel on non-grass patches): water lifts it, but driving
## over it without mopping loads the wheels and leaves paint tracks (Robot._paint_trail).
@export var fresh_paint := false
## How many of the stains are paint (counted from the last one) and their colour (human: red, yellow; no blue, it read as water).
@export var paint_stains := 1
@export var paint_color := Color(0.92, 0.16, 0.14)  ## dried paint (stain_kind tinta_seca)
## Fresh paint colours, one per paint stain in turn (red, yellow). Each texel keeps its own colour in
## a small colour map (PAINT_PX), so a red track over yellow paint mixes into orange (human).
@export var paint_colors: Array = [Color(0.92, 0.16, 0.14), Color(1.0, 0.8, 0.1), Color(0.16, 0.45, 0.95)]
const PAINT_PX := 32  ## paint colour texels per m
const TYRE_COLOR := Color(0.07, 0.065, 0.06)  ## tyre rubber marks (dried-paint floors draw stains from the paint map)
var _pcol_img: Image
var _pcol_tex: ImageTexture
var _pcol_dirty := false
## Caked dust (human: "poeira pesada"): a wide soft layer that changes the floor colour a lot and
## that any single wet pass lifts at once (no upgrade needed). Stored in B below CAKED_BASE.
@export var caked_dust := false
## Wood floors: once clean (done), the waxer (product &"cera") polishes them; waxed = all of it shines.
@export var waxable := false
## Starts spotless and done (a floor that only asks for wax).
@export var start_clean := false
## 0..1: how close to a mirror this floor gets once waxed (floor_clean.gdshader wax_mirror).
@export var wax_mirror := 0.0
var waxed := false
var _wax_img: Image
var _wax_tex: ImageTexture
## Soap suds on the floor (Sabão + SQUARE, human: the scrub must show): own small mask, R8 at FOAM_PX,
## made on first use (most floors never get suds). Água with the mop rinses it. Drawn as puffy suds by
## floor_clean.gdshader (suds.gdshaderinc). Not in the clean %: a visual step like the rug foam.
const FOAM_PX := 32
const FOAM_SNAP := 0.08  ## rinsed suds below this pop to 0 (no leftover bits)
var _foam_img: Image
var _foam_tex: ImageTexture
var _foam_sum := 0.0
const FOAM_EVAP := 0.14   ## suds per second that pop away on a floor with nothing to clean (human)
var _foam_row := 0
var _wax_sum := 0.0
var _wax_cov := 0  ## reachable wax texels actually covered (>= 0.5): what the eye sees as waxed
var _pol_cov := 0  ## reachable texels polished (>= 0.5)
## Wax texels the robot can reach (1 = never reached: under furniture, along walls) and how many
## can; the wax % counts only those, nothing is waxed for free (human).
var _wax_skip := PackedByteArray()
var _wax_total := 1.0
var _wax_dirty := false
const WAX_PX := 64  ## wax texels per m: a crisp path like the wet trail (human: "esfumaçado")
const WAX_FILL_S := 1.3  ## s: leftover unwaxed spots dissolve in after wax completion (_wax_finish)
## What the stains (mask G) are: &"mancha" (water), &"oleo" (degreaser), &"tinta_seca" (dry paint: thinner). See DirtKinds.
@export var stain_kind := &"mancha"
## Puddles: Vector3(world x, world z, radius m) each (the level puts them around the bath).
@export var puddle_spots: Array = []
## Water (m² x depth) the last clean() call drank from puddles: Robot adds it to the tank.
var absorbed := 0.0
## Grass height mown so far (m² x height, only grows): RobotAudio diffs it each frame for the snips.
var mowed_total := 0.0

const GRASS_CUT := 0.08

var grass_field: GrassField

var _img: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
var _res := Vector2i.ZERO
var _initial_dirt := 0.0
var _dirt := 0.0
## Same split per channel (x dust incl. caked dust and puddles, y stain G, z paint/grass A): the HUD's
## per-kind sub-bars (kind_amounts). Kept in step with _dirt, no image scans.
var _k_init := Vector3.ZERO
var _k_left := Vector3.ZERO
## Below this amount a kind is not listed (stray specks).
const KIND_MIN := 0.5
var _dirty_tex := false


static func clock() -> float:
	return Time.get_ticks_msec() / 1000.0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	mesh = plane
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	var dir := FLOORS_DIR + (tex_id if tex_id != "" else material_id) + "/"
	_mat.set_shader_parameter(&"albedo_tex", load(dir + "albedo.jpg"))
	_mat.set_shader_parameter(&"normal_tex", load(dir + "normal.jpg"))
	_mat.set_shader_parameter(&"rough_tex", load(dir + "rough.jpg"))
	if ResourceLoader.exists(dir + "ao.jpg"):
		_mat.set_shader_parameter(&"ao_tex", load(dir + "ao.jpg"))
	_mat.set_shader_parameter(&"grime_tex", load(GRIME))
	_mat.set_shader_parameter(&"tile_m", tile_m)
	_mat.set_shader_parameter(&"uv_rot", deg_to_rad(uv_rot_deg))
	_mat.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	_mat.set_shader_parameter(&"paint_color", paint_color)
	_mat.set_shader_parameter(&"checker_n", checker_n)
	_mat.set_shader_parameter(&"film_max", film_max)
	_mat.set_shader_parameter(&"wax_mirror", wax_mirror)
	_mat.set_shader_parameter(&"checker_dark", checker_dark)
	_mat.set_shader_parameter(&"dry_seconds", DRY_SECONDS)
	for k in [&"porosity", &"albedo_gain", &"saturation", &"normal_depth", &"rough_mult"]:
		_mat.set_shader_parameter(k, get(k))
	if grass:
		_mat.set_shader_parameter(&"grass_shade", 0.04)
		_mat.set_shader_parameter(&"grass_noise", GrassField.noise_texture())
		_mat.set_shader_parameter(&"normal_depth", 0.2)  # stylized lawn: almost flat under the blades
	_mat.set_shader_parameter(&"oil", 1.0 if stain_kind == &"oleo" else 0.0)
	_mat.set_shader_parameter(&"dry_paint", 1.0 if stain_kind == &"tinta_seca" else 0.0)
	if waxable:
		_build_wax()
	material_override = _mat
	_build_mask()
	if grass:
		grass_field = GrassField.new()
		grass_field.patch = self
		add_child(grass_field)


func _process(_delta: float) -> void:
	_mat.set_shader_parameter(&"now", clock())
	if waxable:
		_mat.set_shader_parameter(&"wax_wanted", 1.0 if wants_wax() else 0.0)
	if _foam_sum > 0.0:
		_foam_evap(_delta)
	if _wipe_row >= 0:
		_wipe_rows(24)
	if _dirty_tex:
		_tex.update(_img)
		_dirty_tex = false


## Grass patches: no grass at all inside the world-space XZ rect (a trimmed "doormat" under a
## room name lying on the lawn, so the name can be depth tested: above the grass, under the robot).
func clear_grass_rect(r: Rect2) -> void:
	if not grass or _img == null:
		return
	var a := _to_px(Vector3(r.position.x, 0, r.position.y))
	var b := _to_px(Vector3(r.end.x, 0, r.end.y))
	for y in range(maxi(mini(a.y, b.y), 0), mini(maxi(a.y, b.y) + 1, _res.y)):
		for x in range(maxi(mini(a.x, b.x), 0), mini(maxi(a.x, b.x) + 1, _res.x)):
			var c := _img.get_pixel(x, y)
			var before := _kind_px(c)
			c.a = 0.0
			var gone := before - _kind_px(c)
			# never was dirt: out of the start total too, so progress is unchanged
			_dirt -= gone.x + gone.y + gone.z
			_initial_dirt -= gone.x + gone.y + gone.z
			_k_left -= gone
			_k_init -= gone
			_img.set_pixel(x, y, c)
	_dirty_tex = true


## 0..1, how much of this patch's starting dirt is gone.
func clean_fraction() -> float:
	if done:
		return 1.0
	if _initial_dirt <= 0.0:
		return 0.0
	# never shows 100% while a visible clump is left (it completes only via _try_complete)
	return minf(clampf(1.0 - _dirt / _initial_dirt, 0.0, 1.0), 0.99)


## Done = almost all of it gone AND nothing the eye can still find (human): scattered specks are
## forgiven and wiped, but a clump you can see stays for the player to clean. Checked at most
## every 0.35 s once past 98.5%.
func _try_complete() -> void:
	if done or _initial_dirt <= 0.0 or 1.0 - _dirt / _initial_dirt < 0.985:
		return
	var t := Time.get_ticks_msec()
	if t < _check_at:
		return
	_check_at = t + 350
	if not _has_visible_clump():
		_complete()


## Any 6 cm cell (reachable texels, every 2nd sampled) whose average dirt reads on screen.
func _has_visible_clump() -> bool:
	const CELL := 8
	for cy in range(0, _res.y, CELL):
		for cx in range(0, _res.x, CELL):
			var sum := 0.0
			var n := 0
			for y in range(cy, mini(cy + CELL, _res.y), 2):
				for x in range(cx, mini(cx + CELL, _res.x), 2):
					if not _unreach.is_empty() and _unreach[y * _res.x + x] == 1:
						continue
					sum += _dirt_px(_img.get_pixel(x, y))
					n += 1
			if n > 4 and sum / n > 0.12:
				return true
	return false


func contains(p: Vector3, margin := 0.0) -> bool:
	var o := _origin()
	return p.x >= o.x - margin and p.z >= o.y - margin \
		and p.x <= o.x + size.x + margin and p.z <= o.y + size.y + margin


## Grass height 0..1 under a world point (0 off grass patches).
func grass_height(p: Vector3) -> float:
	var px := _to_px(p)
	if not grass or px.x < 0 or px.y < 0 or px.x >= _res.x or px.y >= _res.y:
		return 0.0
	return _img.get_pixel(px.x, px.y).a


func mask_texture() -> Texture2D:
	return _tex


## Floor state under a world point: x = dust, y = stain, z = wetness (0..1).
func sample(p: Vector3, now := clock(), dry_seconds := DRY_SECONDS) -> Vector3:
	var px := _to_px(p)
	if px.x < 0 or px.y < 0 or px.x >= _res.x or px.y >= _res.y:
		return Vector3.ZERO
	var c := _img.get_pixel(px.x, px.y)
	var wet := 0.0 if c.b < -100.0 else clampf(1.0 - (now - c.b) / dry_seconds, 0.0, 1.0)
	if _puddle(c.b) > 0.0:
		wet = 1.0
	return Vector3(c.r, c.g, wet)


## Brush at a world point. vacuum = dust removed per call at the center (0..1),
## mop = true wets the floor and scrubs stains (and some dust). Returns dirt removed.
## mow = grass height removed per call (grass patches; never below GRASS_CUT).
## product = what the mop carries (DirtKinds.PRODUCTS): each stain kind comes off only with its product
## (oil: degreaser, dry paint: thinner); &"cera" does not wet, it waxes a finished wood floor (wax()).
func clean(p: Vector3, radius: float, vacuum: float, mop: bool, mop_power: float, now := clock(), mow := 0.0, product := &"agua", wet := 1.0) -> float:
	if mop and product == &"cera":
		wax(p, radius, mop_power)
		mop = false  # the waxer is not a wet mop: below it only vacuums
	var scrub := mop and DirtKinds.cleans(stain_kind, product)
	if not contains(p, radius):
		return 0.0
	var c := _to_px(p)
	var r := int(ceil(radius * texels_per_m))
	var rs := r + int(ceil(REACH_SPILL * texels_per_m)) if not _unreach.is_empty() else r
	var spill_d := float(rs) / float(r)  # dirt under props: wiped only at the brush rim
	# water runs under props (chair legs, box edges): a wider ring there, so the wet patch never shows
	# the square footprint cut out of it (human)
	if mop and not _unreach.is_empty():
		rs = maxi(rs, int(ceil(float(r) * UNDER_WET)))
	# fresh paint lifts with water or soap (human: the circle finishes almost everything); the thinner is for dried paint
	var wet_paint := mop and not grass and (product == &"agua" or product == &"desengordurante")
	var removed := 0.0
	absorbed = 0.0
	var drunk := 0.0
	for y in range(maxi(c.y - rs, 0), mini(c.y + rs + 1, _res.y)):
		for x in range(maxi(c.x - rs, 0), mini(c.x + rs + 1, _res.x)):
			var d := Vector2(x - c.x, y - c.y).length() / float(r)
			if not _unreach.is_empty() and _unreach[y * _res.x + x] == 1:
				# never drivable: wiped along with the reachable dirt next to it (same strength)
				if mop and d <= UNDER_WET:
					var uw := _img.get_pixel(x, y)
					if _puddle(uw.b) <= 0.0 and uw.b > CAKED_BASE:
						var hw := 1.0 - smoothstep(0.92, 1.0, d)  # same crisp rim as the reachable floor
						if hw > 0.02:
							uw.b = maxf(uw.b, now - (1.0 - hw) * DRY_SECONDS * 0.5)
							_img.set_pixel(x, y, uw)
				if d <= spill_d:
					var u := _img.get_pixel(x, y)
					if _puddle(u.b) > 0.0:
						drunk += _puddle(u.b)
						u.b = now  # the water under the bath edge goes with the puddle
						_img.set_pixel(x, y, u)
					if u.r > 0.0 or (scrub and u.g > 0.0) or (wet_paint and u.a > 0.0) or (mop and u.b <= CAKED_BASE):
						u.r = maxf(u.r - maxf(vacuum, mop_power * 0.5 if mop else 0.0), 0.0)
						if scrub:
							u.g = maxf(u.g - mop_power * 1.6, 0.0)
						if u.r < CLEAN_SNAP: u.r = 0.0
						if scrub and u.g < STAIN_SNAP: u.g = 0.0
						if wet_paint: u.a = 0.0
						if mop and u.b <= CAKED_BASE: u.b = NEVER_WET
						_img.set_pixel(x, y, u)
				continue
			if d > 1.0:
				continue
			var fall := 1.0 - d * d  # soft edge: only for the wet trail (dries from its borders in)
			# cleaning is crisp: full strength under the whole robot, a short soft rim (no smudgy path)
			var hard := 1.0 - smoothstep(0.92, 1.0, d)
			var px := _img.get_pixel(x, y)
			var before := _kind_px(px)
			var pk := _puddle(px.b)
			px.r = maxf(px.r - vacuum * hard, 0.0)
			if mop:
				var wet_now := px.b > now - 4.0
				if scrub:
					px.g = maxf(px.g - mop_power * hard * (1.6 if wet_now else 1.0), 0.0)
				px.r = maxf(px.r - mop_power * 0.5 * hard, 0.0)
				if wet_paint:
					# fresh paint: one wet pass lifts it (human: it already costs a lot of water)
					px.a = 0.0 if hard > 0.3 else maxf(px.a - mop_power * hard * 1.3, 0.0)
				# wet exactly under the robot (crisp path); the trail still dries in a gradient along
				# its length because older parts were wetted earlier
				# wet < 1: the tank is running dry (Robot._empty_fade), same width but a weaker, drier stamp
				if hard * wet > 0.02:
					px.b = maxf(px.b, now - (1.0 - hard * wet) * DRY_SECONDS * lerpf(1.0, 0.5, wet))
					_wet_liquid[y * _res.x + x] = 0 if product == &"agua" else 1  # wipe_dry dries water only
			elif px.g > 0.0 and px.b > -100.0 and DirtKinds.cleans(stain_kind, product):
				# second pass without water: the floor is still wet there, so the brush keeps scrubbing
				# the stain, weaker as it dries (human: rewet costs water, this rewards coming back fast)
				var w := clampf(1.0 - (now - px.b) / DRY_SECONDS, 0.0, 1.0)
				if w > 0.0:
					px.g = maxf(px.g - mop_power * hard * 1.4 * w, 0.0)
					if hard > 0.0 and px.g < STAIN_SNAP:
						px.g = 0.0
			if pk > 0.0 and hard > 0.0:
				# the vacuum drinks the standing water; what is left under it is just damp and dries
				var nk := maxf(pk - vacuum * PUDDLE_DRINK * hard, 0.0)
				drunk += pk - nk
				px.b = PUDDLE_BASE - nk * PUDDLE_SPAN if nk > CLEAN_SNAP else now
			if grass and mow > 0.0:
				var a0 := px.a
				px.a = maxf(px.a - mow * hard, minf(px.a, GRASS_CUT))
				mowed_total += (a0 - px.a) / float(texels_per_m * texels_per_m)
			# a brushed pixel with only a faint leftover counts as clean (no invisible micro-dirt
			# the player can never find); only where the brush actually touched (hard > 0)
			if hard > 0.0:
				if px.r < CLEAN_SNAP:
					px.r = 0.0
				if scrub and px.g < STAIN_SNAP:  # stains only snap while mopping (with the right item)
					px.g = 0.0
				if wet_paint and px.a < CLEAN_SNAP:
					px.a = 0.0
			var gone := before - _kind_px(px)
			removed += gone.x + gone.y + gone.z
			_k_left -= gone
			_img.set_pixel(x, y, px)
	_dirt -= removed
	absorbed = drunk / float(texels_per_m * texels_per_m)
	_dirty_tex = true
	_try_complete()
	return removed


## Scrub (Robot side brushes, SQUARE): stains lift SCRUB_STAIN x faster than the mop, SCRUB_WET_BOOST x
## more where the floor is wet; on a dry floor only SCRUB_DRY of it (a dry brush does little). Needs the
## right product for the stain kind, like the mop. The disc sticks out past the round body, so inside it
## the unreachable band along walls and props (_unreach) is brushed too: visual only, never counted.
## soap = the brush lays detergent (wets the floor like the mop). Returns dirt removed.
const SCRUB_STAIN := 2.2
const SCRUB_WET_BOOST := 1.5
const SCRUB_DRY := 0.35


func scrub(p: Vector3, radius: float, vacuum: float, power: float, now := clock(), product := &"agua", soap := false) -> float:
	if grass or not contains(p, radius):
		return 0.0
	var c := _to_px(p)
	var r := maxi(int(ceil(radius * texels_per_m)), 1)
	var lifts := DirtKinds.cleans(stain_kind, product)
	var removed := 0.0
	for y in range(maxi(c.y - r, 0), mini(c.y + r + 1, _res.y)):
		for x in range(maxi(c.x - r, 0), mini(c.x + r + 1, _res.x)):
			var d := Vector2(x - c.x, y - c.y).length() / float(r)
			if d > 1.0:
				continue
			var hard := 1.0 - smoothstep(0.8, 1.0, d)
			var px := _img.get_pixel(x, y)
			if soap and hard > 0.02 and _puddle(px.b) <= 0.0:
				px.b = maxf(px.b, now - (1.0 - hard) * DRY_SECONDS * 0.5)
				_wet_liquid[y * _res.x + x] = 1  # soap film: never wiped dry
			var wet := 0.0 if px.b < -100.0 else clampf(1.0 - (now - px.b) / DRY_SECONDS, 0.0, 1.0)
			var k := power * hard * SCRUB_STAIN * lerpf(SCRUB_DRY, SCRUB_WET_BOOST, wet)
			if not _unreach.is_empty() and _unreach[y * _res.x + x] == 1:
				# the band the round body never reaches: brushed, not counted (it never was in the %)
				px.r = 0.0 if px.r - vacuum * hard < CLEAN_SNAP else px.r - vacuum * hard
				if lifts:
					px.g = 0.0 if px.g - k < STAIN_SNAP else px.g - k
				_img.set_pixel(x, y, px)
				continue
			var before := _kind_px(px)
			px.r = maxf(px.r - vacuum * hard, 0.0)
			if lifts and px.g > 0.0:
				px.g = maxf(px.g - k, 0.0)
				if hard > 0.0 and px.g < STAIN_SNAP and wet > 0.0:
					px.g = 0.0
			if hard > 0.0 and px.r < CLEAN_SNAP:
				px.r = 0.0
			var gone := before - _kind_px(px)
			removed += gone.x + gone.y + gone.z
			_k_left -= gone
			_img.set_pixel(x, y, px)
	_dirt -= removed
	_dirty_tex = true
	_try_complete()
	return removed


## Dryer (Secador): dries the floor in a soft disc. amount = seconds of drying added at the centre
## (the wet time is pushed back); standing water shrinks too (it evaporates, no tank refill).
## phase 0..3 = only one texel of each 2x2 (the robot cycles it, 4x amount: the same drying at a quarter
## of the cost, human: no stutter); -1 = every texel.
func dry(p: Vector3, radius: float, amount: float, now := clock(), phase := -1, rim := 0.82) -> void:
	if not contains(p, radius) or amount <= 0.0:
		return
	var c := _to_px(p)
	var r := maxi(int(ceil(radius * texels_per_m)), 1)
	var touched := false
	for y in range(maxi(c.y - r, 0), mini(c.y + r + 1, _res.y)):
		for x in range(maxi(c.x - r, 0), mini(c.x + r + 1, _res.x)):
			var d := Vector2(x - c.x, y - c.y).length() / float(r)
			if d > 1.0:
				continue
			if phase >= 0 and (x & 1) + 2 * (y & 1) != phase:
				continue
			var k := 1.0 - smoothstep(rim, 1.0, d)  # the whole footprint, a small soft rim (human)
			var px := _img.get_pixel(x, y)
			var pk := _puddle(px.b)
			if pk > 0.0:
				var nk := maxf(pk - amount * k / DRY_SECONDS * 0.5, 0.0)
				_dirt -= pk - nk
				_k_left.x -= pk - nk
				px.b = PUDDLE_BASE - nk * PUDDLE_SPAN if nk > CLEAN_SNAP else now - DRY_SECONDS * 0.5
			elif px.b > now - DRY_SECONDS:
				px.b -= amount * k
				if px.b <= now - DRY_SECONDS:
					px.b = NEVER_WET
			else:
				continue
			touched = true
			_img.set_pixel(x, y, px)
	if touched:
		_dirty_tex = true
		_try_complete()


## Thinner ruins carpet (human rule, same as Rug.ruin): a permanent bleached patch nothing cleans. Own R8
## mask at RUIN_PX (made on first use), drawn by floor_clean.gdshader ruin_tex.
const RUIN_PX := 64
const RUIN_ON := 0.5
var _ruin_img: Image
var _ruin_tex: ImageTexture
var _n_ruined := 0


## Carpet floors (Carpet016, dirty_carpet, the carpete_* variants): the ones thinner ruins.
func is_carpet() -> bool:
	return material_id.to_lower().contains("carpet")


func ruin(p: Vector3, radius: float, amount: float) -> void:
	if not is_carpet() or not contains(p, radius) or amount <= 0.0:
		return
	if _ruin_img == null:
		_ruin_img = Image.create(maxi(int(size.x * RUIN_PX), 2), maxi(int(size.y * RUIN_PX), 2), false, Image.FORMAT_R8)
		_ruin_tex = ImageTexture.create_from_image(_ruin_img)
		_mat.set_shader_parameter(&"ruin_tex", _ruin_tex)
	var o := _origin()
	var c := Vector2((p.x - o.x) * RUIN_PX, (p.z - o.y) * RUIN_PX)
	var r := radius * RUIN_PX
	var w := _ruin_img.get_width()
	var h := _ruin_img.get_height()
	var touched := false
	for y in range(maxi(int(c.y - r), 0), mini(int(c.y + r) + 1, h)):
		for x in range(maxi(int(c.x - r), 0), mini(int(c.x + r) + 1, w)):
			var d := Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() / r
			if d > 1.0:
				continue
			var v0 := _ruin_img.get_pixel(x, y).r
			var v1 := minf(v0 + amount * (1.0 - smoothstep(0.7, 1.0, d)), 1.0)
			if v1 <= v0:
				continue
			_ruin_img.set_pixel(x, y, Color(v1, 0, 0))
			if v0 < RUIN_ON and v1 >= RUIN_ON:
				_n_ruined += 1
			touched = true
	if touched:
		_ruin_tex.update(_ruin_img)


## Share of this carpet bleached by thinner (0..1, permanent): the room ledger's penalty.
func ruined_fraction() -> float:
	if _ruin_img == null:
		return 0.0
	return float(_n_ruined) / float(_ruin_img.get_width() * _ruin_img.get_height())


## Suds 0..1 over a wet-mask texel (FOAM_PX is coarser than texels_per_m).
func _foam_texel(x: int, y: int) -> float:
	if _foam_img == null:
		return 0.0
	var fx := clampi(x * FOAM_PX / texels_per_m, 0, _foam_img.get_width() - 1)
	var fy := clampi(y * FOAM_PX / texels_per_m, 0, _foam_img.get_height() - 1)
	return _foam_img.get_pixel(fx, fy).r


## Wet floor that is already drying (wetted >= min_age s ago) is wiped dry at once by the robot's
## cloth when it drives over without mopping (human-approved test mechanic). Only B (wet time)
## changes: dust, stains, puddles, caked dust and the counting stay untouched, and a freshly
## mopped floor (younger than min_age) keeps its "second pass while wet" scrub.
## Returns how many texels were dried (for a sheen / swish).
func wipe_dry(p: Vector3, radius: float, now := clock(), min_age := DRY_SECONDS * WIPE_MIN_AGE) -> int:
	if not contains(p, radius):
		return 0
	var c := _to_px(p)
	var r := maxi(int(ceil(radius * texels_per_m)), 1)
	var r2 := float(r * r)
	var n := 0
	for y in range(maxi(c.y - r, 0), mini(c.y + r + 1, _res.y)):
		for x in range(maxi(c.x - r, 0), mini(c.x + r + 1, _res.x)):
			if float((x - c.x) * (x - c.x) + (y - c.y) * (y - c.y)) > r2:
				continue
			var px := _img.get_pixel(x, y)
			# a real wet time (not never / puddle / caked), still wet, and old enough
			if px.b < -100.0 or px.b <= now - DRY_SECONDS or now - px.b < min_age:
				continue
			# water only: soap film, degreaser, thinner (and anything with suds on it) stay wet
			if _wet_liquid[y * _res.x + x] != 0 or _foam_texel(x, y) > 0.02:
				continue
			px.b = NEVER_WET
			_img.set_pixel(x, y, px)
			n += 1
	if n > 0:
		_dirty_tex = true
	return n


func _origin() -> Vector2:
	return Vector2(global_position.x - size.x * 0.5, global_position.z - size.y * 0.5)


func _to_px(p: Vector3) -> Vector2i:
	var o := _origin()
	return Vector2i(int((p.x - o.x) * texels_per_m), int((p.z - o.y) * texels_per_m))


func _build_mask() -> void:
	_res = Vector2i(maxi(int(size.x * texels_per_m), 4), maxi(int(size.y * texels_per_m), 4))
	_img = Image.create(_res.x, _res.y, false, Image.FORMAT_RGBAF)
	_wet_liquid = PackedByteArray()
	_wet_liquid.resize(_res.x * _res.y)
	var noise := FastNoiseLite.new()
	noise.seed = dirt_seed
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = dirt_seed * 7919
	var stains := _make_stains(rng)
	# caked dust: one or two wide soft areas (texel centre x, y and radius)
	var cakes: Array[Vector3] = []
	if caked_dust:
		var cr := RandomNumberGenerator.new()
		cr.seed = dirt_seed * 31 + 7
		for i in 2:
			cakes.append(Vector3(cr.randf_range(0.3, 0.7) * _res.x, cr.randf_range(0.3, 0.7) * _res.y, cr.randf_range(0.4, 0.6) * texels_per_m))
	# puddles in texel units (x, y, radius)
	var pud: Array[Vector3] = []
	var po0 := _origin()
	for s: Vector3 in puddle_spots:
		pud.append(Vector3((s.x - po0.x) * texels_per_m, (s.y - po0.y) * texels_per_m, s.z * texels_per_m))
	# stains are rasterised only inside their own bounding boxes (much cheaper than every stain at
	# every texel); st / pt hold the stain / paint amount per texel
	var st := PackedFloat32Array()
	st.resize(_res.x * _res.y)
	var pt := PackedFloat32Array()
	pt.resize(_res.x * _res.y)
	var tt := PackedFloat32Array()  # tyre marks per texel (a dried-paint floor colours them rubber)
	tt.resize(_res.x * _res.y)
	var pci := PackedInt32Array()  # which paint stain (colour) owns each texel
	pci.resize(_res.x * _res.y)
	if not grass:
		for s: Dictionary in stains:
			if s.k == &"car":
				_stamp_car(st, tt)
				continue
			var is_paint: bool = s.get("paint", false)
			var ck: int = s.get("pk", 0)
			var bb := _stain_bbox(s).intersection(Rect2i(Vector2i.ZERO, _res))
			for y in range(bb.position.y, bb.end.y):
				for x in range(bb.position.x, bb.end.x):
					var wob := noise.get_noise_2d(x * 3.0 + 500.0, y * 3.0) * 0.35
					var v := _stain_at(s, Vector2(x, y), wob * 0.5 if is_paint else wob)
					var i := y * _res.x + x
					if is_paint:
						if v > pt[i]:
							pci[i] = ck
						pt[i] = maxf(pt[i], v)
					else:
						st[i] = maxf(st[i], v)
						if s.k == &"tire":
							tt[i] = maxf(tt[i], v)
	var total := 0.0
	var kt := Vector3.ZERO
	for y in _res.y:
		for x in _res.x:
			var dust := clampf(0.55 + noise.get_noise_2d(x, y) * 0.8, 0.15, 1.0)
			if not dusty:
				dust = 0.0
			var stain := st[y * _res.x + x]
			var paint := pt[y * _res.x + x]
			var tall := paint  # A: grass height on lawns, fresh paint elsewhere
			if grass:
				dust = 0.0
				stain = 0.0
				# mown on the left, rising to tall on the right, with soft wavy tufts
				var u := float(x) / _res.x
				tall = clampf(smoothstep(0.15, 0.75, u + noise.get_noise_2d(x * 2.0, y * 2.0 + 900.0) * 0.25), GRASS_CUT, 1.0)
			var bb := NEVER_WET
			if caked_dust and not grass:
				var k := 0.0
				for cb: Vector3 in cakes:
					var dd := Vector2(x - cb.x, y - cb.y).length() / cb.z + noise.get_noise_2d(x * 1.5 + 300.0, y * 1.5) * 0.45
					k = maxf(k, 1.0 - smoothstep(0.55, 1.0, dd))
				if k > 0.02:
					bb = CAKED_BASE - k * 1000.0
			for ps: Vector3 in pud:
				var pd := Vector2(x - ps.x, y - ps.y).length() / ps.z + noise.get_noise_2d(x * 2.0 + 700.0, y * 2.0) * 0.3
				var pk := 1.0 - smoothstep(0.55, 1.0, pd)
				if pk > 0.02 and pk > _puddle(bb):
					bb = PUDDLE_BASE - pk * PUDDLE_SPAN
			var cpx := Color(dust, stain, bb, tall)
			_img.set_pixel(x, y, cpx)
			kt += _kind_px(cpx)
	total = kt.x + kt.y + kt.z
	_initial_dirt = total
	_dirt = total
	_k_init = kt
	_k_left = kt
	_tex = ImageTexture.create_from_image(_img)
	_mat.set_shader_parameter(&"mask_tex", _tex)
	if not grass:
		_build_paint_colours(pt, pci, tt)
	var o := _origin()
	_mat.set_shader_parameter(&"mask_origin", o)
	_mat.set_shader_parameter(&"mask_size", Vector2(_res) / float(texels_per_m))


## Dirt the robot can never drive over (under the counter, behind the bath, under a block) stays drawn
## (a stain running under the counter looks right) but does not count toward the %. It goes away
## with the reachable dirt next to it: the brush also wipes unreachable texels up to REACH_SPILL
## past its rim, and completing the patch wipes everything. `reach` (Callable(Vector2 world xz) ->
## bool) is the level's map (TestRoom._clear_unreachable_dirt: flood fill from the robot start).
func clear_unreachable(reach: Callable) -> void:
	clear_unreachable_with(reach, [])


## Same, and texels inside `wipe` (world XZ rects, e.g. under the dock) lose their dirt outright.
func clear_unreachable_with(reach: Callable, wipe: Array) -> void:
	var po := _origin()
	# stains are placed again, now only where the robot can reach (human: no stain running under
	# furniture, or under the dock), so every stain can be cleaned whole
	if not grass and stain_count > 0:
		_place_ok = func(w: Vector2) -> bool:
			for r: Rect2 in wipe:
				if r.grow(0.1).has_point(w):
					return false
			return reach.call(w)
		_moved = false
		var rng := RandomNumberGenerator.new()
		rng.seed = dirt_seed * 7919
		_make_stains(rng)  # cheap dry run: rebuild the mask only if a stain had to move
		if _moved:
			_build_mask()
		_place_ok = Callable()
	# only the no-dirt rects near this patch matter (the fade below is per texel)
	var mine := Rect2(po, size).grow(WIPE_FADE)
	wipe = wipe.filter(func(r: Rect2) -> bool: return r.intersects(mine))
	_unreach = PackedByteArray()
	_unreach.resize(_res.x * _res.y)
	var kt := Vector3.ZERO
	# the map is read per 2 x 2 texels (1.6 cm: still a smooth edge, 4x cheaper at load)
	for by in range(0, _res.y, 2):
		for bx in range(0, _res.x, 2):
			var ok: bool = reach.call(Vector2(po.x + (bx + 1.0) / texels_per_m, po.y + (by + 1.0) / texels_per_m))
			for y in range(by, mini(by + 2, _res.y)):
				for x in range(bx, mini(bx + 2, _res.x)):
					if not wipe.is_empty():
						# no dirt inside the rects, fading back in over WIPE_FADE m around them (no hard square)
						var wp := Vector2(po.x + (x + 0.5) / texels_per_m, po.y + (y + 0.5) / texels_per_m)
						var f := 1.0
						for r: Rect2 in wipe:
							var dx := maxf(maxf(r.position.x - wp.x, wp.x - r.end.x), 0.0)
							var dz := maxf(maxf(r.position.y - wp.y, wp.y - r.end.y), 0.0)
							f = minf(f, smoothstep(0.0, WIPE_FADE, Vector2(dx, dz).length()))
						if f < 1.0:
							var c := _img.get_pixel(x, y)
							var cb := c.b if c.b > CAKED_BASE or f * _caked(c.b) > 0.02 else NEVER_WET
							if cb <= CAKED_BASE: cb = CAKED_BASE - _caked(c.b) * f * 1000.0
							_img.set_pixel(x, y, Color(c.r * f, c.g * f, cb, c.a if grass else c.a * f))
							_dirty_tex = true
					if not ok:
						_unreach[y * _res.x + x] = 1
					else:
						kt += _kind_px(_img.get_pixel(x, y))
	_initial_dirt = kt.x + kt.y + kt.z
	_dirt = _initial_dirt
	_k_init = kt
	_k_left = kt
	if waxable and _wax_img:
		_count_wax_reach()
	if start_clean:
		_img.fill(Color(0, 0, NEVER_WET, 0))
		_dirty_tex = true
		_initial_dirt = 1.0
		_dirt = 0.0
		_k_init = Vector3.ZERO
		_k_left = Vector3.ZERO
		done = true


## The patch hit 100%: wipe the last crumbs (it really is spotless), sweep a shine across it and
## pop sparkles (human: "nossa, yes, está limpo" — a quick celebration in passing).
func _complete() -> void:
	# no hitch (human: the screen flicked before the shine): the leftover crumbs fade out in the
	# shader under the shine band, the mask is wiped a few rows per frame meanwhile (_wipe_rows)
	done = true
	_dirt = 0.0
	_k_left = Vector3.ZERO
	_wipe_row = 0
	var s := CleanSparkles.new()
	s.area = size
	s.floor_mat = _mat
	add_child(s)
	completed.emit(self)


## Stain shapes (human: "todas iguais, redondas"): blob (round, wobbly), smear (a dragged streak,
## strong where it started, thinning and fading out), splat (a drop with little droplets around)
## and, on concrete, tyre marks (two parallel curved bands with a tread rhythm). Pixel units.
func _make_stains(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var t := texels_per_m
	for i in stain_count:
		var first := out.size()
		var kind := [&"blob", &"smear", &"splat"][(i + dirt_seed) % 3] as StringName
		if tire_marks and i == 0:
			kind = &"tire"
		# a spot whose whole stain stays where the robot can reach (tyre marks cross anyway)
		var clear_m: float = {&"blob": 0.32, &"smear": 0.45, &"splat": 0.36}.get(kind, 0.0)
		var c := Vector2.ZERO
		for attempt in 24:
			c = Vector2(rng.randf_range(0.15, 0.85) * _res.x, rng.randf_range(0.15, 0.85) * _res.y)
			if _place_ok.is_null() or clear_m <= 0.0 or _spot_clear(c, clear_m):
				break
			_moved = true
		match kind:
			&"blob":
				out.append({k = kind, c = c, r = rng.randf_range(0.12, 0.3) * t})
			&"smear":
				var dir := Vector2.from_angle(rng.randf() * TAU)
				var len := rng.randf_range(0.45, 0.8) * t
				out.append({k = kind, c = c - dir * len * 0.5, d = dir, len = len, w = rng.randf_range(0.07, 0.11) * t})
			&"splat":
				out.append({k = &"blob", c = c, r = rng.randf_range(0.09, 0.14) * t})
				for j in rng.randi_range(5, 9):
					var a := rng.randf() * TAU
					var dist := rng.randf_range(0.16, 0.32) * t
					out.append({k = &"blob", c = c + Vector2.from_angle(a) * dist, r = rng.randf_range(0.015, 0.04) * t})
			&"tire":
				# an arc across the whole patch: centre far off to one side, tread bands 5 cm wide
				var bend := rng.randf_range(2.5, 4.0) * t
				var ang := rng.randf() * TAU
				if bend + ang > -1.0:  # (rng drawn as before: the other stains keep their places)
					out.append({k = &"car"})  # a car manoeuvre in world space (_stamp_car), not a patch arc
		if fresh_paint and i >= stain_count - paint_stains:
			for j in range(first, out.size()):
				out[j]["paint"] = true
				out[j]["pk"] = i
	return out


func _stain_at(s: Dictionary, p: Vector2, wob: float) -> float:
	match s.k:
		&"blob":
			return smoothstep(1.0, 0.55, (p - s.c).length() / s.r + wob)
		&"smear":
			var rel: Vector2 = p - s.c
			var along := clampf(rel.dot(s.d) / (s.len as float), 0.0, 1.0)
			var dd: Vector2 = s.d
			var side: float = (rel - dd * along * (s.len as float)).length()
			var w: float = s.w * lerpf(1.0, 0.35, along)  # thins out where it was dragged to
			var v := smoothstep(1.0, 0.5, side / w + wob * 0.8)
			return v * lerpf(1.0, 0.35, along * along)
		&"tire":
			var off: float = (p - s.o).length() - s.r  # signed distance across the arc
			var v := 0.0
			for band in [-0.5, 0.5]:
				v = maxf(v, smoothstep(1.0, 0.6, absf(off - band * s.gap) / (s.w * 0.5) + wob * 0.4))
			# tread: blocks every ~3 cm along the arc
			var along: float = (p - s.o).angle() * s.r
			var tread := 0.55 + 0.45 * smoothstep(-0.2, 0.3, sin(along / (0.03 * texels_per_m) * TAU))
			return v * tread * 0.85
	return 0.0


## Spread the end-of-patch wipe over frames (a 256 x 256 mask in one frame is a visible hitch).
func _wipe_rows(n: int) -> void:
	var y1 := mini(_wipe_row + n, _res.y)
	for y in range(_wipe_row, y1):
		for x in _res.x:
			var px := _img.get_pixel(x, y)
			if px.r > 0.0 or px.g > 0.0 or px.a > (GRASS_CUT if grass else 0.0) or px.b <= CAKED_BASE or _puddle(px.b) > 0.0:
				if _puddle(px.b) > 0.0: px.b = FloorPatch.clock()  # damp, dries out
				px.r = 0.0
				if px.b <= CAKED_BASE: px.b = NEVER_WET
				px.g = 0.0
				px.a = minf(px.a, GRASS_CUT) if grass else 0.0
				_img.set_pixel(x, y, px)
	_wipe_row = y1
	if _wipe_row >= _res.y:
		_wipe_row = -1
		_dirty_tex = true


## Dirt a mask texel holds: dust + stain + (grass above the cut | fresh paint).
func _dirt_px(px: Color) -> float:
	return px.r + px.g + (maxf(px.a - GRASS_CUT, 0.0) if grass else px.a) + _caked(px.b) + _puddle(px.b)


## _dirt_px split per channel: x dust (R + caked dust + puddle: the scanner calls it all poeira),
## y stain (G, stain_kind), z fresh paint (A) or tall grass.
func _kind_px(px: Color) -> Vector3:
	return Vector3(px.r + _caked(px.b) + _puddle(px.b), px.g, maxf(px.a - GRASS_CUT, 0.0) if grass else px.a)


## Dirt kinds this patch started with (DirtKinds.KINDS ids) -> [left, initial], in a fixed order
## (dust, stain, paint/grass). Sum over a room's patches for the room's per-kind bars (CleanHud).
func kind_amounts() -> Dictionary:
	var out := {}
	var ids: Array[StringName] = [&"poeira", stain_kind, &"grama" if grass else &"tinta"]
	for i in 3:
		if _k_init[i] >= KIND_MIN:
			out[ids[i]] = [0.0 if done else maxf(_k_left[i], 0.0), _k_init[i]]
	return out


## kind -> 0..1 cleaned, this patch alone.
func kind_fractions() -> Dictionary:
	var out := {}
	var a := kind_amounts()
	for k: StringName in a:
		out[k] = clampf(1.0 - a[k][0] / a[k][1], 0.0, 1.0)
	return out


static func _caked(b: float) -> float:
	return clampf((CAKED_BASE - b) / 1000.0, 0.0, 1.0)


## Standing water depth 0..1 (0 when B is a wet time, never wet or caked dust).
static func _puddle(b: float) -> float:
	if b >= PUDDLE_BASE or b < PUDDLE_BASE - PUDDLE_SPAN - 1.0:
		return 0.0
	return clampf((PUDDLE_BASE - b) / PUDDLE_SPAN, 0.0, 1.0)


## Fresh paint at a world point (0 on lawns and off the patch).
func paint_at(p: Vector3) -> float:
	var c := _to_px(p)
	if grass or c.x < 0 or c.y < 0 or c.x >= _res.x or c.y >= _res.y:
		return 0.0
	return _img.get_pixel(c.x, c.y).a


## Paint dropped by the robot's wheels (a soft dot of `radius` m). Re-dirties the patch: its %
## goes down and a finished patch can be completed again.
func add_paint(p: Vector3, radius: float, amount: float, color := Color(0.92, 0.16, 0.14)) -> void:
	if grass or not contains(p):
		return
	var c := _to_px(p)
	var r := maxi(int(ceil(radius * texels_per_m)), 1)
	var added := 0.0
	for y in range(maxi(c.y - r, 0), mini(c.y + r + 1, _res.y)):
		for x in range(maxi(c.x - r, 0), mini(c.x + r + 1, _res.x)):
			var d := Vector2(x - c.x, y - c.y).length() / float(r)
			if d > 1.0:
				continue
			var px := _img.get_pixel(x, y)
			var v := maxf(px.a, amount * (1.0 - smoothstep(0.6, 1.0, d)))
			if v > 0.02:
				_tint_paint(x, y, color, px.a, amount)
			added += v - px.a
			px.a = v
			_img.set_pixel(x, y, px)
	if _pcol_dirty:
		_pcol_tex.update(_pcol_img)
		_pcol_dirty = false
	if added > 0.0:
		_dirt += added
		_initial_dirt += added
		_k_left.z += added
		_k_init.z += added
		done = false
		_dirty_tex = true


## A fading wet smear (no cleaning): after the mop is released the robot drags a little water a few
## more centimetres (Robot._wet_tail). strength 1 = just wetted, 0 = already dry.
func wet_trace(p: Vector3, radius: float, strength: float, now := clock()) -> void:
	if not contains(p, radius) or strength <= 0.0:
		return
	var c := _to_px(p)
	var r := maxi(int(ceil(radius * texels_per_m)), 1)
	for y in range(maxi(c.y - r, 0), mini(c.y + r + 1, _res.y)):
		for x in range(maxi(c.x - r, 0), mini(c.x + r + 1, _res.x)):
			var d := Vector2(x - c.x, y - c.y).length() / float(r)
			if d > 1.0:
				continue
			var k := strength * (1.0 - smoothstep(0.5, 1.0, d))
			var px := _img.get_pixel(x, y)
			px.b = maxf(px.b, now - (1.0 - k) * DRY_SECONDS)
			_img.set_pixel(x, y, px)
	_dirty_tex = true


## True if a stain centred at texel `c` with clearance `rad_m` stays on reachable floor.
func _spot_clear(c: Vector2, rad_m: float) -> bool:
	var po := _origin()
	var wc := po + c / texels_per_m
	if not _place_ok.call(wc):
		return false
	for k in 12:
		var d := Vector2.from_angle(TAU * k / 12.0)
		if not _place_ok.call(wc + d * rad_m) or not _place_ok.call(wc + d * rad_m * 0.5):
			return false
	return true


## Texel box a stain can touch (wobble margin included); tyre marks cover the whole patch.
func _stain_bbox(s: Dictionary) -> Rect2i:
	match s.k:
		&"blob":
			var r: float = s.r * 1.7
			var c: Vector2 = s.c
			return Rect2i(Vector2i(c - Vector2(r, r)), Vector2i(ceili(r * 2.0) + 1, ceili(r * 2.0) + 1))
		&"smear":
			var a: Vector2 = s.c
			var b: Vector2 = a + (s.d as Vector2) * (s.len as float)
			var m: float = s.w * 1.8
			var lo := a.min(b) - Vector2(m, m)
			var hi := a.max(b) + Vector2(m, m)
			return Rect2i(Vector2i(lo), Vector2i(hi - lo) + Vector2i.ONE * 2)
	return Rect2i(Vector2i.ZERO, _res)


## Waxed amount 0..1 of the whole patch: wax APPLIED (circle with Cera; milky, not shiny yet).
func wax_fraction() -> float:
	if not waxable or _wax_img == null:
		return 0.0
	if waxed or _wax_total - _wax_cov <= _wax_crumbs():
		return 1.0  # all laid (polished texels still count as waxed): Encerar reads 100% on its own
	return minf(float(_wax_cov) / _wax_total, 0.99)


## Texels that may stay unwaxed / unpolished and still count as done (the same crumbs rule for both bars).
func _wax_crumbs() -> float:
	return maxf(4.0, _wax_total * 0.003)


## Polished amount 0..1 (SQUARE over applied wax: the milky wax turns into the mirror shine).
func polish_fraction() -> float:
	if not waxable or _wax_img == null:
		return 0.0
	if waxed:
		return 1.0
	return minf(float(_pol_cov) / _wax_total, 0.99)


## The ONE definition of wax progress per texel (R wax, G polish): the HUD bars, the completion check, the
## scanner and the sonar shader (same 0.5 cut) all read these. Needs polish = waxed AND not polished.
const WAX_ON := 0.5
const POL_ON := 0.5
static func texel_needs_polish(r: float, g: float) -> bool:
	return r >= WAX_ON and g < POL_ON


## Waxed and polished: what counts toward polish_fraction().
static func texel_polished(r: float, g: float) -> bool:
	return r >= WAX_ON and g >= POL_ON


## True when this floor is asking for wax (clean wood, not polished yet).
func wants_wax() -> bool:
	return waxable and done and not waxed


func _build_wax() -> void:
	var r := Vector2i(maxi(int(size.x * WAX_PX), 2), maxi(int(size.y * WAX_PX), 2))
	# R wax applied, G polished, B clock() when last polished (the short star twinkle; NEVER_WET = never)
	_wax_img = Image.create(r.x, r.y, false, Image.FORMAT_RGBAF)
	_wax_img.fill(Color(0, 0, NEVER_WET, 0))
	_wax_tex = ImageTexture.create_from_image(_wax_img)
	_mat.set_shader_parameter(&"wax_tex", _wax_tex)


## Wax step 1 (circle with Cera, human: "só pode encerar depois de ter limpado todo o chão de madeira").
## Does nothing until the patch is done. Lays milky wax; the shine comes with polish().
## Wax cover 0..1 under a world point (1 = already waxed, or nothing to wax there).
func wax_at(p: Vector3) -> float:
	if not wants_wax() or _wax_img == null or not contains(p, 0.0):
		return 1.0
	var o := _origin()
	var x := clampi(int((p.x - o.x) * WAX_PX), 0, _wax_img.get_width() - 1)
	var y := clampi(int((p.z - o.y) * WAX_PX), 0, _wax_img.get_height() - 1)
	return _wax_img.get_pixel(x, y).r


## Polish 0..1 under a world point (1 = done or nothing to polish).
func polish_at(p: Vector3) -> float:
	if not wants_wax() or _wax_img == null or not contains(p, 0.0):
		return 1.0
	var o := _origin()
	var x := clampi(int((p.x - o.x) * WAX_PX), 0, _wax_img.get_width() - 1)
	var y := clampi(int((p.z - o.y) * WAX_PX), 0, _wax_img.get_height() - 1)
	return _wax_img.get_pixel(x, y).g


func wax(p: Vector3, radius: float, _amount: float) -> void:
	_wax_brush(p, radius, false)


## Wax step 2 (SQUARE, the polish pad): full shine where there is wax, a soft halo past it. Done at ~99.7% of
## the reachable floor polished -> mirror shine fills in + sparkles + waxed_done.
func polish(p: Vector3, radius: float) -> void:
	_wax_brush(p, radius, true)


## Two masks (human): R wax (white paste, laid by the circle), G polish (the gloss, square). Three states,
## shown with the SAME cuts the logic and the scanner use (WAX_ON, POL_ON; floor_clean.gdshader):
## bare wood (R < WAX_ON), white paste (waxed, G < POL_ON), deep glossy wood (both).
## Wax brush: a clean round stamp, the robot's full footprint (WAX_STAMP x the brush radius).
## Polish brush: a crisp round disc, only where there is wax. Where it touches the wax boundary it
## smudges the edge like rubbing a chalk line: the wax + polish masks are blurred a few cm outward (a
## tail always below WAX_ON: it never counts and reads as a soft edge only). Far from wax it does nothing.
const WAX_STAMP := 1.0  ## the wax stamp IS the robot footprint (human)
const SMUDGE_RINGS := [1.0, 2.0, 3.0]  ## feather rings in wax texels (64/m: 1.6 cm each)
const SMUDGE_KEEP := 0.8      ## each smudge step keeps this much (the tail dies out in a few cm)
const TAIL_MAX := WAX_ON - 0.04
func _wax_brush(p: Vector3, radius: float, pol: bool) -> void:
	_check_rug_cover()
	if not pol:
		radius *= WAX_STAMP
	if not wants_wax() or not contains(p, radius):
		return
	var o := _origin()
	var now := clock()
	var c := Vector2((p.x - o.x) * WAX_PX, (p.z - o.y) * WAX_PX)
	var r := radius * WAX_PX
	var w := _wax_img.get_width()
	var h := _wax_img.get_height()
	var y0 := maxi(int(c.y - r), 0)
	var y1 := mini(int(c.y + r) + 1, h)
	var x0 := maxi(int(c.x - r), 0)
	var x1 := mini(int(c.x + r) + 1, w)
	var edge := false  # the polisher is over a wax boundary (waxed and bare texels both under it)
	if pol:
		var any_w := false
		var any_b := false
		for y in range(y0, y1, 3):
			for x in range(x0, x1, 3):
				if Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() <= r:
					if _wax_img.get_pixel(x, y).r >= WAX_ON:
						any_w = true
					else:
						any_b = true
		if not any_w:
			return  # far from any wax: the polisher does nothing
		edge = any_b
	var src := _wax_img.duplicate() as Image if edge else null  # the smudge reads the old masks
	for y in range(y0, y1):
		for x in range(x0, x1):
			var d := Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() / r
			if d > 1.0:
				continue
			if _under_rug(x, y):
				continue  # the rug covers the floor: no wax or shine under it (human)
			var px := _wax_img.get_pixel(x, y)
			var counts := _wax_skip.is_empty() or _wax_skip[y * w + x] == 0
			if pol:
				if px.r >= WAX_ON:
					var ng := maxf(px.g, 1.0 - smoothstep(0.9, 1.0, d))  # crisp round polish on the wax
					if ng > px.g + 0.02:
						px.b = now  # just polished: the stars twinkle a moment (shader, from now - B)
					if counts and not texel_polished(px.r, px.g) and texel_polished(px.r, ng):
						_pol_cov += 1
					px.g = ng
				elif edge:
					# feather (human: the polisher softens the wax edge as it passes): a ROUND falloff from the
					# nearest wax, rings of 12 taps at 1..3 texels weighted by distance (max, not a box mean:
					# no square steps at corners, ~5 cm reach). Only real wax spreads: it never creeps.
					var fr := 0.0
					var fg := 0.0
					for ring: float in SMUDGE_RINGS:
						var wgt := 1.0 - ring / 4.0  # 0 just past the last ring
						for a in 12:
							var off := Vector2.from_angle(a * TAU / 12.0 + ring * 0.4) * ring
							var q := src.get_pixel(clampi(x + roundi(off.x), 0, w - 1), clampi(y + roundi(off.y), 0, h - 1))
							if q.r >= WAX_ON:
								fr = maxf(fr, q.r * wgt)
								fg = maxf(fg, q.g * wgt)
					fr *= fr * (3.0 - 2.0 * fr)  # eased: soft at both ends
					px.r = maxf(px.r, minf(fr * SMUDGE_KEEP, TAIL_MAX))
					px.g = maxf(px.g, fg * fg * (3.0 - 2.0 * fg) * SMUDGE_KEEP)
			else:
				var k := 1.0 - smoothstep(0.9, 1.0, d)  # a clean round stamp, crisp (human)
				var nv := maxf(px.r, k)
				if counts:
					_wax_sum += nv - px.r
					if px.r < WAX_ON and nv >= WAX_ON:
						if px.g >= POL_ON:
							_pol_cov += 1  # smudged gloss was already there: waxed = polished
						_wax_cov += 1
				px.r = nv
			_wax_img.set_pixel(x, y, px)
	_wax_tex.update(_wax_img)
	# done only when what is left is crumbs: counted by covered texels, not by the summed amount (a
	# faint half-waxed strip used to add up, and a whole chunk was finished for free; human: "faltava um
	# pedação e você completou"). Every floor that takes wax goes through here.
	if pol and _wax_total - _pol_cov <= _wax_crumbs():
		waxed = true
		_wax_finish()
		var s := CleanSparkles.new()
		s.area = size
		s.floor_mat = _mat
		add_child(s)
		waxed_done.emit(self)


## Polish done: the last unpolished spots fill in over WAX_FILL_S in the shader (wax_fill_t, edges
## first, noisy islands last, eased in/out); the image is set to full only when it ends (no per-frame CPU).
func _wax_finish() -> void:
	if not is_inside_tree():
		_wax_img.fill(Color(1, 1, NEVER_WET, 0))
		_wax_tex.update(_wax_img)
		return
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: _mat.set_shader_parameter(&"wax_fill_t", t), 0.0, 1.0, WAX_FILL_S) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_wax_img.fill(Color(1, 1, NEVER_WET, 0))
		_wax_tex.update(_wax_img)
		_mat.set_shader_parameter(&"wax_fill_t", 0.0))


## Paint colour map: each paint texel's colour from the stain that painted it (lower res, linear).
func _build_paint_colours(pt: PackedFloat32Array, pci: PackedInt32Array, tt: PackedFloat32Array) -> void:
	var r := Vector2i(maxi(int(size.x * PAINT_PX), 2), maxi(int(size.y * PAINT_PX), 2))
	_pcol_img = Image.create(r.x, r.y, false, Image.FORMAT_RGBA8)  # A 0 = tyre mark (rubber, never oil or paint)
	var dried := stain_kind == &"tinta_seca"
	var base: Color = paint_color if dried or paint_colors.is_empty() else paint_colors[0]  # dried paint: its own colour
	_pcol_img.fill(base)
	var step := float(texels_per_m) / PAINT_PX
	for cy in r.y:
		for cx in r.x:
			var x := mini(int((cx + 0.5) * step), _res.x - 1)
			var y := mini(int((cy + 0.5) * step), _res.y - 1)
			var i := y * _res.x + x
			if pt[i] <= 0.0 and _near_tyre(tt, x, y, int(step)):
				var tc := TYRE_COLOR if dried else base
				tc.a = 0.0
				_pcol_img.set_pixel(cx, cy, tc)  # tyre marks stay rubber, not paint or oil (A 0)
			elif pt[i] > 0.0 and not paint_colors.is_empty():
				_pcol_img.set_pixel(cx, cy, paint_colors[pci[i] % paint_colors.size()])
	# grow the colours a texel into the unpainted border (no base-colour fringe at the paint edge)
	_pcol_tex = ImageTexture.create_from_image(_pcol_img)
	_mat.set_shader_parameter(&"paint_tex", _pcol_tex)


## Paint colour under a world point (what the wheels pick up).
func paint_color_at(p: Vector3) -> Color:
	if _pcol_img == null:
		return paint_color
	var o := _origin()
	var x := clampi(int((p.x - o.x) * PAINT_PX), 0, _pcol_img.get_width() - 1)
	var y := clampi(int((p.z - o.y) * PAINT_PX), 0, _pcol_img.get_height() - 1)
	return _pcol_img.get_pixel(x, y)


## Wheel paint landing on a mask texel (x, y): on bare floor it takes the wheel colour, over wet paint
## it mixes (red over yellow -> orange), more so the more paint the wheels carry.
func _tint_paint(x: int, y: int, color: Color, had: float, amount: float) -> void:
	if _pcol_img == null:
		return
	var cx := clampi(int(x * float(PAINT_PX) / texels_per_m), 0, _pcol_img.get_width() - 1)
	var cy := clampi(int(y * float(PAINT_PX) / texels_per_m), 0, _pcol_img.get_height() - 1)
	var old := _pcol_img.get_pixel(cx, cy)
	# the newest paint covers the old one (human); a few texels share one colour texel, so the edge
	# where it meets other paint comes out as a soft gradient (the colour map is filtered)
	_pcol_img.set_pixel(cx, cy, old.lerp(color, 0.25))  # several mask texels share one colour texel
	_pcol_dirty = true


## Paint mixes like pigment, not light: yellow + blue = green, red + yellow = orange (geometric
## blend of the reflectances, a cheap subtractive mix).
static func mix_paint(a: Color, b: Color, t: float) -> Color:
	var f := func(x: float, y: float) -> float: return pow(maxf(x, 0.02), 1.0 - t) * pow(maxf(y, 0.02), t)
	return Color(f.call(a.r, b.r), f.call(a.g, b.g), f.call(a.b, b.b))


## Wax the robot can never reach (under furniture, along walls) is left out of the count, so the
## last percent is never a spot nobody can get to (human); it is not waxed for free either: it
## shines only once the whole floor is done.
func _count_wax_reach() -> void:
	var w := _wax_img.get_width()
	_wax_skip = PackedByteArray()
	_wax_skip.resize(w * _wax_img.get_height())
	var n := 0
	var k := float(texels_per_m) / WAX_PX
	for y in _wax_img.get_height():
		for x in w:
			var mx := mini(int((x + 0.5) * k), _res.x - 1)
			var my := mini(int((y + 0.5) * k), _res.y - 1)
			if _unreach[my * _res.x + mx] == 1:
				_wax_skip[y * w + x] = 1
	# the reach map is grown by less than the brush (so dirt is never left out of reach); the waxer
	# also reaches past the body against walls (Robot touch reach). Grow the reachable part by the
	# rest, so the visible band along walls and furniture counts: it was 12-20% of a floor, finished
	# for free (human: "faltavam uns 10 a 15% e você completou"). What stays skipped is really under
	# furniture.
	_wax_skip = _shrink_skip(_wax_skip, w, _wax_img.get_height(), int(ceil(0.06 * WAX_PX)))
	for v in _wax_skip:
		if v == 0:
			n += 1
	_wax_total = maxf(n, 1.0)


## Separable box erosion of the skip mask (1 = skipped) by `r` texels.
static func _shrink_skip(src: PackedByteArray, w: int, h: int, r: int) -> PackedByteArray:
	var tmp := src.duplicate()
	for y in h:
		for x in w:
			if src[y * w + x] == 1:
				for k in range(maxi(x - r, 0), mini(x + r + 1, w)):
					if src[y * w + k] == 0:
						tmp[y * w + x] = 0
						break
	var out := tmp.duplicate()
	for y in h:
		for x in w:
			if tmp[y * w + x] == 1:
				for k in range(maxi(y - r, 0), mini(y + r + 1, h)):
					if tmp[k * w + x] == 0:
						out[y * w + x] = 0
						break
	return out

## FloorMirror's reflection texture (only floors with wax_mirror > 0).
func set_mirror(tex: Texture2D, props_tex: Texture2D) -> void:
	_mat.set_shader_parameter(&"mirror_tex", tex)
	_mat.set_shader_parameter(&"mirror_props_tex", props_tex)


## Suds laid by the soapy scrub brushes (amount per call at the centre, soft rim).
## cap: suds never pass it here (Ensaboar lays a thin soapy film; the scrub whips it up to 1).
func add_foam(p: Vector3, radius: float, amount: float, cap := 1.0) -> void:
	if grass or not contains(p, radius):
		return
	if _foam_img == null:
		var r := Vector2i(maxi(int(size.x * FOAM_PX), 2), maxi(int(size.y * FOAM_PX), 2))
		_foam_img = Image.create(r.x, r.y, false, Image.FORMAT_R8)
		_foam_tex = ImageTexture.create_from_image(_foam_img)
		_mat.set_shader_parameter(&"foam_tex", _foam_tex)
		_mat.set_shader_parameter(&"has_foam", 1.0)
	_foam_brush(p, radius, func(v: float, k: float) -> float: return maxf(v, minf(v + amount * k, cap)))


## Água with the mop: the suds wash away across the whole disc; small bits snap to 0. Returns suds removed.
func rinse_foam(p: Vector3, radius: float, amount: float) -> float:
	if _foam_img == null or _foam_sum <= 0.0 or not contains(p, radius):
		return 0.0
	var before := _foam_sum
	_foam_brush(p, radius, func(v: float, k: float) -> float:
		var nv := maxf(v - amount * k, 0.0)
		return 0.0 if k > 0.2 and nv < FOAM_SNAP else nv)
	return maxf(before - _foam_sum, 0.0)


## Suds 0..1 under a world point.
func foam_at(p: Vector3) -> float:
	if _foam_img == null or not contains(p, 0.0):
		return 0.0
	var o := _origin()
	var x := clampi(int((p.x - o.x) * FOAM_PX), 0, _foam_img.get_width() - 1)
	var y := clampi(int((p.z - o.y) * FOAM_PX), 0, _foam_img.get_height() - 1)
	return _foam_img.get_pixel(x, y).r


## Total suds on this floor (texel sum; tests).
func foam_total() -> float:
	return _foam_sum


func _foam_brush(p: Vector3, radius: float, fn: Callable) -> void:
	var o := _origin()
	var c := Vector2((p.x - o.x) * FOAM_PX, (p.z - o.y) * FOAM_PX)
	var r := maxf(radius * FOAM_PX, 1.0)
	for y in range(maxi(int(c.y - r), 0), mini(int(c.y + r) + 1, _foam_img.get_height())):
		for x in range(maxi(int(c.x - r), 0), mini(int(c.x + r) + 1, _foam_img.get_width())):
			var d := Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() / r
			if d > 1.0:
				continue
			var k := 1.0 - smoothstep(0.7, 1.0, d)
			var v0 := _foam_img.get_pixel(x, y).r
			var v1: float = fn.call(v0, k)
			_foam_img.set_pixel(x, y, Color(v1, 0, 0))
			_foam_sum += _foam_img.get_pixel(x, y).r - v0
	_foam_tex.update(_foam_img)


## Aspirar (Água + SQUARE): a bigger dust-cleaning radius (human: a clean, even finish, no blotches).
## Budgeted: each call does one texel of every SUCK_STRIDE x SUCK_STRIDE block (`phase` cycles them, so
## the whole ring is covered every SUCK_STRIDE^2 frames with that much `amount`), smooth radial falloff
## (soft outer edge, no noise). Skips the inside of r_in (the body's own vacuum). Returns a few world
## points where real dust was lifted (SuctionFX greys its swirl with them).
const SUCK_STRIDE := 3
func suck(p: Vector3, r_in: float, r_out: float, amount: float, phase: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	if grass or not contains(p, r_out):
		return out
	var c := _to_px(p)
	var r := r_out * texels_per_m
	var ri := r_in * texels_per_m
	var ox := phase % SUCK_STRIDE
	var oy := phase / SUCK_STRIDE
	var removed := 0.0
	var o := _origin()
	var y0 := maxi(int(c.y - r), 0)
	y0 += posmod(oy - y0, SUCK_STRIDE)
	var x0 := maxi(int(c.x - r), 0)
	x0 += posmod(ox - x0, SUCK_STRIDE)
	for y in range(y0, mini(int(c.y + r) + 1, _res.y), SUCK_STRIDE):
		for x in range(x0, mini(int(c.x + r) + 1, _res.x), SUCK_STRIDE):
			var dd := Vector2(x - c.x, y - c.y).length()
			if dd > r or dd < ri:
				continue
			var px := _img.get_pixel(x, y)
			if px.r <= 0.0:
				continue
			var k := 1.0 - smoothstep(0.78, 1.0, dd / r)  # soft smooth outer edge
			var unreach := not _unreach.is_empty() and _unreach[y * _res.x + x] == 1
			var before := _kind_px(px)
			px.r = maxf(px.r - amount * k, 0.0)
			if px.r < CLEAN_SNAP and k > 0.5:
				px.r = 0.0
			_img.set_pixel(x, y, px)
			if unreach:
				continue  # never in the % (same rule as clean)
			var gone := before - _kind_px(px)
			removed += gone.x + gone.y + gone.z
			_k_left -= gone
			if gone.x > 0.05 and out.size() < 8:
				out.append(Vector3(o.x + (x + 0.5) / texels_per_m, p.y, o.y + (y + 0.5) / texels_per_m))
	if removed > 0.0:
		_dirt -= removed
		_dirty_tex = true
		_try_complete()
	return out


## The polisher dragging a little wax off a waxed area onto bare wood (human): the carried wax runs out
## along the path as a faint paste + gloss tail (R capped below WAX_ON: off the wax it never counts), soft
## round edge. On waxed floor the gloss counts like polish(). v 0..1: the robot
## passes its carried wax, so it is a continuous ramp from full shine at the wax edge down to 0.
func smear_polish(p: Vector3, radius: float, v: float) -> void:
	if not wants_wax() or _wax_img == null or not contains(p, radius) or v <= 0.01:
		return
	v = minf(v, 1.0)
	var o := _origin()
	var c := Vector2((p.x - o.x) * WAX_PX, (p.z - o.y) * WAX_PX)
	var r := radius * WAX_PX
	for y in range(maxi(int(c.y - r), 0), mini(int(c.y + r) + 1, _wax_img.get_height())):
		for x in range(maxi(int(c.x - r), 0), mini(int(c.x + r) + 1, _wax_img.get_width())):
			var d := Vector2(x + 0.5 - c.x, y + 0.5 - c.y).length() / r
			if d > 1.0:
				continue
			if _under_rug(x, y):
				continue  # the rug covers the floor: no wax or shine under it (human)
			var px := _wax_img.get_pixel(x, y)
			var nv := v * (1.0 - smoothstep(0.4, 1.0, d))
			if nv > px.g or (px.r < TAIL_MAX and nv * 0.6 > px.r):
				if px.r < WAX_ON:
					px.r = maxf(px.r, minf(nv * 0.6, TAIL_MAX))  # the paste thins out along the path
				if (_wax_skip.is_empty() or _wax_skip[y * _wax_img.get_width() + x] == 0) and not texel_polished(px.r, px.g) and texel_polished(px.r, nv):
					_pol_cov += 1  # the shiny smear reached waxed floor: it counts, like polish()
				px.g = maxf(px.g, nv)
				_wax_img.set_pixel(x, y, px)
	_wax_tex.update(_wax_img)


## Suds on a spot with nothing to clean (no dust, no stain) pop away by themselves, like a wet floor
## drying (human); over dirt they stay for the normal cycle. A band of rows per frame (cheap): every
## row is visited each FOAM_BANDS frames with that much time.
const FOAM_BANDS := 8
func _foam_evap(delta: float) -> void:
	var h := _foam_img.get_height()
	var w := _foam_img.get_width()
	var rows := ceili(float(h) / FOAM_BANDS)
	var dt := delta * FOAM_BANDS
	var sx := float(_res.x) / w
	var sy := float(_res.y) / h
	var changed := false
	for y in range(_foam_row, mini(_foam_row + rows, h)):
		for x in w:
			var v := _foam_img.get_pixel(x, y).r
			if v <= 0.0:
				continue
			var m := _img.get_pixel(mini(int((x + 0.5) * sx), _res.x - 1), mini(int((y + 0.5) * sy), _res.y - 1))
			if m.r > 0.05 or m.g > 0.05:
				continue  # something to clean here: the soap stays
			var jit := 0.6 + 0.8 * float((x * 7 + y * 13) % 5) / 4.0  # pops unevenly, organic
			var nv := v - FOAM_EVAP * jit * dt
			if nv < FOAM_SNAP * 0.5:
				nv = 0.0
			_foam_img.set_pixel(x, y, Color(nv, 0, 0))
			_foam_sum += _foam_img.get_pixel(x, y).r - v  # the stored (8-bit) value: no drift
			changed = true
	_foam_row = 0 if _foam_row + rows >= h else _foam_row + rows
	if changed:
		_foam_tex.update(_foam_img)
	if _foam_sum < 0.001:
		_foam_sum = 0.0


## Floor under a rug (wax texels), never waxed or polished: the rug always covers the floor (human: the
## waxer "crossed" the rug). Built from the rugs lazily and rebuilt when one moves (a crooked rug
## straightening). Empty when no rug lies on this patch.
var _rug_cover := PackedByteArray()
var _rug_sig := INF


func _check_rug_cover() -> void:
	if not _wax_img or not is_inside_tree():
		return
	var rugs := get_tree().get_nodes_in_group(Rug.GROUP)
	var sig := 0.0
	for rug: Rug in rugs:
		sig += rug.global_position.length() * 3.1 + rug.global_rotation.y * 7.7 + rug.size.length()
	if sig == _rug_sig:
		return
	_rug_sig = sig
	_rug_cover = PackedByteArray()
	var w := _wax_img.get_width()
	var h := _wax_img.get_height()
	var o := _origin()
	var y0 := global_position.y
	for rug: Rug in rugs:
		var reach := maxf(rug.size.x, rug.size.y) * 0.75  # a box around the rug (any yaw)
		var c := rug.global_position
		var xa := maxi(int((c.x - reach - o.x) * WAX_PX), 0)
		var xb := mini(int((c.x + reach - o.x) * WAX_PX) + 1, w)
		var ya := maxi(int((c.z - reach - o.y) * WAX_PX), 0)
		var yb := mini(int((c.z + reach - o.y) * WAX_PX) + 1, h)
		if xa >= xb or ya >= yb:
			continue
		if _rug_cover.is_empty():
			_rug_cover.resize(w * h)
		for y in range(ya, yb):
			for x in range(xa, xb):
				if rug.contains(Vector3(o.x + (x + 0.5) / WAX_PX, y0, o.y + (y + 0.5) / WAX_PX)):
					_rug_cover[y * w + x] = 1


func _under_rug(x: int, y: int) -> bool:
	return not _rug_cover.is_empty() and _rug_cover[y * _wax_img.get_width() + x] == 1


## Tyre marks near texel (x, y), sampled a paint cell around it (the colour map is coarser than the
## stain mask: without this the rubber edge blurs into the paint colour, a blue fringe).
func _near_tyre(tt: PackedFloat32Array, x: int, y: int, reach: int) -> bool:
	for oy in [-reach, 0, reach]:
		for ox in [-reach, 0, reach]:
			var xx := clampi(x + ox, 0, _res.x - 1)
			var yy := clampi(y + oy, 0, _res.y - 1)
			if tt[yy * _res.x + xx] > 0.05:
				return true
	return false


## Car tyre marks (human: a real car manoeuvring in the garage, entering through the door). Real scale:
## CAR_TREAD tyres, CAR_TRACK between left and right, CAR_BASE wheelbase. The rear axle follows a path
## (straight in through the door, a turning arc, a short straight); the front axle runs CAR_BASE ahead
## along the heading, so in a turn the front wheels sweep wider than the rear (as on a real car). Two
## manoeuvres: the latest dark, an older one fainter turning the other way. Drawn in WORLD space over
## tire_area, so every tyre floor of the garage draws the same marks (no seam); soft fades at both
## ends and near the walls (never cut at a wall), not at the door.
const CAR_TRACK := 1.5
const CAR_BASE := 2.4
const CAR_TREAD := 0.2
const CAR_STEP := 0.02  ## m between stamps along a track


func _stamp_car(st: PackedFloat32Array, tt: PackedFloat32Array) -> void:
	var area := tire_area if tire_area.size != Vector2.ZERO else Rect2(_origin(), size)
	var door := tire_door if tire_door != Vector2.INF else Vector2(area.get_center().x, area.end.y)
	var inward := Vector2(0, -1)
	var door_edge := 3  # 0 -x, 1 +x, 2 -z, 3 +z: the door side never fades (the car came through it)
	var de := [absf(door.x - area.position.x), absf(area.end.x - door.x), absf(door.y - area.position.y), absf(area.end.y - door.y)]
	door_edge = de.find(de.min())
	inward = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)][door_edge]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(area)  # the same manoeuvre on every patch of the area
	var s0 := 1.0 if rng.randf() < 0.5 else -1.0
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.5
	var o := _origin()
	var t := float(texels_per_m)
	var mine := Rect2(o, size).grow(CAR_TREAD)
	for m in 2:
		var turn := s0 * (1.0 if m == 0 else -1.0)
		var strength := 1.0 if m == 0 else 0.4
		var lat0 := (rng.randf() - 0.5) * 0.5
		# rear axle path: [position, heading] every CAR_STEP
		var rear: Array[Vector2] = []
		var head: Array[Vector2] = []
		var side := Vector2(-inward.y, inward.x)
		var p := door - inward * 0.4 + side * lat0
		var h := inward
		var l1 := rng.randf_range(0.3, 0.7)
		var rad := rng.randf_range(2.6, 3.4)
		var ang := deg_to_rad(rng.randf_range(35.0, 60.0))
		var l2 := rng.randf_range(0.2, 0.5)
		var n1 := int(l1 / CAR_STEP)
		var n2 := int(rad * ang / CAR_STEP)
		var n3 := int(l2 / CAR_STEP)
		for k in n1 + n2 + n3:
			rear.append(p)
			head.append(h)
			if k >= n1 and k < n1 + n2:
				h = h.rotated(turn * CAR_STEP / rad)
			p += h * CAR_STEP
		# four tyres: rear left/right on the path, front left/right CAR_BASE ahead along the heading
		for front in [false, true]:
			for sd in [-0.5, 0.5]:
				var pts: Array[Vector2] = []
				for k in rear.size():
					var c: Vector2 = rear[k] + (head[k] * CAR_BASE if front else Vector2.ZERO)
					pts.append(c + Vector2(-head[k].y, head[k].x) * CAR_TRACK * sd)
				var total := (pts.size() - 1) * CAR_STEP
				for k in range(1, pts.size()):
					var c: Vector2 = pts[k]
					if not mine.has_point(c):
						continue
					var dir: Vector2 = (pts[k] - pts[k - 1]).normalized()
					var nrm := Vector2(-dir.y, dir.x)
					var s := k * CAR_STEP
					var ends := smoothstep(0.0, 0.45, s) * smoothstep(0.0, 0.45, total - s)
					_stamp_tyre(st, tt, c, dir, nrm, s, ends * strength, area, door_edge, noise, o, t)


func _stamp_tyre(st: PackedFloat32Array, tt: PackedFloat32Array, c: Vector2, dir: Vector2, nrm: Vector2, s: float, k: float, area: Rect2, door_edge: int, noise: FastNoiseLite, o: Vector2, t: float) -> void:
	if k <= 0.005:
		return
	var half := CAR_TREAD * 0.5
	var sub := 0.7 / t  # sub-texel steps: no holes when the stamp is rotated
	var al := -CAR_STEP * 0.5
	while al <= CAR_STEP * 0.5:
		var lat := -half
		while lat <= half:
			var w := c + dir * al + nrm * lat
			var x := int((w.x - o.x) * t)
			var y := int((w.y - o.y) * t)
			if x >= 0 and y >= 0 and x < _res.x and y < _res.y:
				# distance to the walls (the door side excluded): fade in the last ~40 cm
				var d := [w.x - area.position.x, area.end.x - w.x, w.y - area.position.y, area.end.y - w.y]
				d[door_edge] = 9.0
				var wall := smoothstep(0.1, 0.45, d.min())
				var band := 1.0 - smoothstep(half * 0.8, half, absf(lat))
				var tread := 0.6 + 0.4 * smoothstep(-0.2, 0.3, sin((s + al) / 0.035 * TAU))  # tread blocks
				tread *= 1.0 - 0.4 * (1.0 - smoothstep(0.004, 0.012, absf(absf(lat) - half * 0.45)))  # grooves
				var patchy := 0.72 + 0.28 * noise.get_noise_2d(w.x * 9.0, w.y * 9.0)
				var v := band * tread * patchy * wall * k * 0.85
				var i := y * _res.x + x
				if v > st[i]:
					st[i] = v
				if v > tt[i]:
					tt[i] = v
			lat += sub
		al += sub
