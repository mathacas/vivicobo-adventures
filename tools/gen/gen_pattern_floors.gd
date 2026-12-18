extends SceneTree
## Generates stylized CLEAN pattern floors (and wall azulejos) as albedo/normal/rough JPGs:
##   assets/textures/floors/<id>/   porcelanato, ladrilho hidraulico, ceramica, lajota, terracota,
##                                  marmore, vinilico, pedra portuguesa, tatame EVA
##   assets/textures/walls/<id>/    Portuguese decorative azulejo panels
## No baked-in grime: dirt only comes from the FloorPatch layers. Every set tiles seamlessly.
## Run (background, ~2 min): bash tools/gpc/qa/godot.sh --headless -s res://tools/gen/gen_pattern_floors.gd [-- only=id1,id2]
## Then: bash tools/gpc/qa/godot.sh --headless --import

const N := 1024

# per-pixel outputs, written by the set functions
var o_c := Color.WHITE
var o_r := 0.5
var o_h := 1.0
var o_a := 1.0  # ambient occlusion (only saved when _render(..., true))
var _noise_data := PackedByteArray()
var _noise2_data := PackedByteArray()


func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	var want := only.split(",", false)
	_prepare_noise()
	var jobs := {
		"porcelanato_claro": _porcelanato.bind(Color(0.88, 0.87, 0.84), Color(0.55, 0.52, 0.5), Color(0.72, 0.7, 0.68)),
		"porcelanato_escuro": _porcelanato.bind(Color(0.15, 0.155, 0.17), Color(0.45, 0.45, 0.5), Color(0.08, 0.08, 0.09)),
		"ceramica_bege": _ceramica.bind(Color(0.80, 0.72, 0.58), Color(0.66, 0.60, 0.50), 0.0),
		"lajota_granilite": _ceramica.bind(Color(0.80, 0.77, 0.70), Color(0.62, 0.60, 0.55), 1.0),
		"terracota": _terracota,
		"marmore_branco": _marmore.bind(Color(0.94, 0.93, 0.91), Color(0.45, 0.45, 0.48)),
		"marmore_preto": _marmore.bind(Color(0.07, 0.07, 0.08), Color(0.78, 0.68, 0.45)),
		"vinilico": _vinilico,
		"ladrilho_azul": _ladrilho.bind(Color(0.10, 0.34, 0.62), Color(0.95, 0.88, 0.70), Color(0.86, 0.62, 0.20)),
		"ladrilho_vermelho": _ladrilho.bind(Color(0.62, 0.16, 0.14), Color(0.94, 0.90, 0.78), Color(0.20, 0.20, 0.22)),
		"ladrilho_verde": _ladrilho.bind(Color(0.14, 0.45, 0.32), Color(0.96, 0.91, 0.72), Color(0.90, 0.70, 0.20)),
		"pedra_portuguesa": _pedra_portuguesa,
		"tatame_eva": _tatame,
		"epoxi_oficina": _epoxi.bind(false),
		"epoxi_oficina_ralo": _epoxi.bind(true),
	}
	for id: String in jobs:
		if not want.is_empty() and id not in want:
			continue
		_render("floors/" + id, jobs[id], 1.4, id.begins_with("epoxi"))
	if want.is_empty() or "azulejo_portugues" in want:
		_render("walls/azulejo_portugues", _azulejo_portugues, 1.6)
		_render("walls/azulejo_portugues_verde", _azulejo_portugues.bind(Color(0.13, 0.42, 0.30), Color(0.97, 0.95, 0.88)), 1.6)
	quit()


func _prepare_noise() -> void:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.006
	n.fractal_octaves = 4
	n.seed = 7
	_noise_data = n.get_seamless_image(N, N).get_data()
	var n2 := FastNoiseLite.new()
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR
	n2.frequency = 0.05
	n2.seed = 11
	_noise2_data = n2.get_seamless_image(N, N).get_data()


## Seamless value noise 0..1 at texel (x, y) (wraps).
func _nz(x: int, y: int) -> float:
	return _noise_data[posmod(y, N) * N + posmod(x, N)] / 255.0


func _nz2(x: int, y: int) -> float:
	return _noise2_data[posmod(y, N) * N + posmod(x, N)] / 255.0


func _hash(a: int, b: int) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)


## Runs fn(x, y) for every texel (it fills o_c, o_r, o_h) and saves the three maps.
func _render(rel: String, fn: Callable, normal_strength: float, with_ao := false) -> void:
	var dir := ProjectSettings.globalize_path("res://assets/textures/" + rel + "/")
	DirAccess.make_dir_recursive_absolute(dir)
	var hs := PackedFloat32Array()
	hs.resize(N * N)
	var ab := PackedByteArray()
	ab.resize(N * N * 3)
	var aob := PackedByteArray()
	aob.resize(N * N)
	var rb := PackedByteArray()
	rb.resize(N * N)
	for y in N:
		for x in N:
			o_a = 1.0
			fn.call(x, y)
			var i := y * N + x
			hs[i] = o_h
			ab[i * 3] = int(clampf(o_c.r, 0.0, 1.0) * 255.0)
			ab[i * 3 + 1] = int(clampf(o_c.g, 0.0, 1.0) * 255.0)
			ab[i * 3 + 2] = int(clampf(o_c.b, 0.0, 1.0) * 255.0)
			rb[i] = int(clampf(o_r, 0.0, 1.0) * 255.0)
			aob[i] = int(clampf(o_a, 0.0, 1.0) * 255.0)
	var nb := PackedByteArray()
	nb.resize(N * N * 3)
	for y in N:
		for x in N:
			var l := hs[y * N + posmod(x - 1, N)]
			var r := hs[y * N + posmod(x + 1, N)]
			var u := hs[posmod(y - 1, N) * N + x]
			var d := hs[posmod(y + 1, N) * N + x]
			var nv := Vector3(-(r - l) * normal_strength, (d - u) * normal_strength, 1.0).normalized()
			var i := (y * N + x) * 3
			nb[i] = int((nv.x * 0.5 + 0.5) * 255.0)
			nb[i + 1] = int((nv.y * 0.5 + 0.5) * 255.0)
			nb[i + 2] = int((nv.z * 0.5 + 0.5) * 255.0)
	Image.create_from_data(N, N, false, Image.FORMAT_RGB8, ab).save_jpg(dir + "albedo.jpg", 0.97)
	Image.create_from_data(N, N, false, Image.FORMAT_RGB8, nb).save_jpg(dir + "normal.jpg", 0.97)
	Image.create_from_data(N, N, false, Image.FORMAT_L8, rb).save_jpg(dir + "rough.jpg", 0.97)
	if with_ao:
		Image.create_from_data(N, N, false, Image.FORMAT_L8, aob).save_jpg(dir + "ao.jpg", 0.97)
	print("OK ", dir)


## Soft 0..1 edge: 0 below a, 1 above b.
func _ss(a: float, b: float, v: float) -> float:
	return smoothstep(a, b, v)


## Distance (texels) to the nearest edge of a square grid with `cell` texels per tile.
func _edge(x: int, y: int, cell: float) -> float:
	var fx := fposmod(x + 0.5, cell)
	var fy := fposmod(y + 0.5, cell)
	return minf(minf(fx, cell - fx), minf(fy, cell - fy))


## Tile height profile: 0 in the grout, 1 on the tile, soft bevel.
func _tile_h(d: float, grout_px: float, bevel_px: float) -> float:
	var t := clampf((d - grout_px * 0.5) / bevel_px, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------------------------------------
# Tile families (tiles per repeat in the comment)
# ---------------------------------------------------------------------------------------------

## Big polished slabs with soft veins (2 per repeat: 0.8 m at tile_m 1.6).
func _porcelanato(x: int, y: int, tile: Color, vein: Color, grout: Color) -> void:
	var cell := N / 2.0
	var h := _tile_h(_edge(x, y, cell), 3.0, 4.0)
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var off := int(_hash(cx, cy) * 400.0)
	var v := _nz(x + off, y + off * 2)
	var veins := 1.0 - absf(v - 0.5) * 2.0
	veins = pow(veins, 9.0) * 0.55 + _nz2(x + off, y) * 0.04
	var c := tile.lerp(vein, clampf(veins, 0.0, 1.0))
	c *= 1.0 + (_hash(cx, cy) - 0.5) * 0.03
	o_c = grout.lerp(c, h)
	o_r = lerpf(0.7, 0.16, h)
	o_h = h


## Glazed ceramic, 6 per repeat. speckle > 0 = granilite chips (lajota).
func _ceramica(x: int, y: int, tile: Color, grout: Color, speckle: float) -> void:
	var cell := N / 6.0
	var d := _edge(x, y, cell)
	var h := _tile_h(d, 4.0, 5.0)
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var c := tile * (1.0 + (_hash(cx, cy) - 0.5) * 0.035 + (_nz(x, y) - 0.5) * 0.03)
	if speckle > 0.0:
		var s := _nz2(x * 3, y * 3)
		var chip := _ss(0.72, 0.76, s) * 0.18 - _ss(0.20, 0.16, s) * 0.12
		c *= 1.0 + chip * speckle
		c = c.lerp(Color(0.55, 0.45, 0.4), _ss(0.9, 0.93, _nz2(x * 5 + 33, y * 5)) * 0.35 * speckle)
	o_c = grout.lerp(c, h)
	o_r = lerpf(0.8, 0.28 + speckle * 0.3, h)
	o_h = h


## Clay tiles, 4 per repeat, warm per-tile variation and a wide grout.
func _terracota(x: int, y: int) -> void:
	var cell := N / 4.0
	var h := _tile_h(_edge(x, y, cell), 9.0, 9.0)
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var k := _hash(cx, cy)
	var base := Color(0.74, 0.38, 0.22).lerp(Color(0.82, 0.48, 0.28), k)
	var c := base * (0.94 + _nz(x, y) * 0.12)
	c = c.lerp(Color(0.62, 0.30, 0.2), _ss(0.55, 0.9, _nz2(x * 2, y * 2)) * 0.25)
	o_c = Color(0.66, 0.58, 0.5).lerp(c, h)
	o_r = lerpf(0.9, 0.62, h)
	o_h = h * (0.9 + _nz(x * 4, y * 4) * 0.1)


## Marble slabs with veins, 2 per repeat.
func _marmore(x: int, y: int, base: Color, vein: Color) -> void:
	var cell := N / 2.0
	var h := _tile_h(_edge(x, y, cell), 2.0, 3.0)
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var off := int(_hash(cx + 5, cy + 9) * 500.0)
	var warp := (_nz(x * 2 + off, y * 2) - 0.5) * 90.0
	var v := _nz(int(x + warp) + off, int(y - warp * 0.5) + off)
	var thick := 1.0 - absf(v - 0.5) * 2.0
	var main := pow(thick, 14.0)
	var fine := pow(1.0 - absf(_nz(x * 3 + off, y * 3 + off) - 0.5) * 2.0, 22.0) * 0.5
	var c := base.lerp(vein, clampf(main * 0.85 + fine * 0.5, 0.0, 1.0))
	c = c.lerp(base * 0.93, _nz(x + 90, y) * 0.25)
	o_c = Color(0.6, 0.6, 0.6).lerp(c, h)
	o_r = lerpf(0.5, 0.1, h)
	o_h = h


## Vinyl: pale blue-grey squares (4 per repeat) with a faint fleck.
func _vinilico(x: int, y: int) -> void:
	var cell := N / 4.0
	var h := _tile_h(_edge(x, y, cell), 1.5, 2.0)
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var c := Color(0.62, 0.71, 0.74) * (1.0 + (_hash(cx, cy) - 0.5) * 0.04)
	c *= 1.0 + (_nz2(x * 4, y * 4) - 0.5) * 0.08
	o_c = Color(0.5, 0.58, 0.6).lerp(c, h)
	o_r = lerpf(0.6, 0.42, h)
	o_h = h


# ---------------------------------------------------------------------------------------------
# Ladrilho hidraulico: 4 x 4 tiles per repeat, tiles mirrored so 2 x 2 form rosettes at the corners.
# ---------------------------------------------------------------------------------------------

func _band(d: float, a: float, b: float, e: float) -> float:
	return _ss(a - e, a + e, d) * (1.0 - _ss(b - e, b + e, d))


func _ladrilho(x: int, y: int, col_a: Color, cream: Color, col_b: Color) -> void:
	var cell := N / 4.0
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var u := fposmod(x + 0.5, cell) / cell
	var v := fposmod(y + 0.5, cell) / cell
	if cx % 2 == 1:
		u = 1.0 - u
	if cy % 2 == 1:
		v = 1.0 - v
	var e := 1.4 / cell
	var d0 := Vector2(u, v).length()
	var d1 := Vector2(1.0 - u, 1.0 - v).length()
	var dm := minf(d0, d1)
	var c := cream
	c = c.lerp(col_a, _band(dm, 0.0, 0.17, e))
	c = c.lerp(col_b, _band(dm, 0.215, 0.275, e))
	c = c.lerp(col_a, _band(dm, 0.33, 0.43, e))
	# diamond in the middle of the tile and a thin frame
	var dia := absf(u - 0.5) + absf(v - 0.5)
	c = c.lerp(col_b, _band(dia, 0.0, 0.1, e))
	c = c.lerp(col_a, _band(dia, 0.16, 0.2, e) * 0.9)
	var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
	c = c.lerp(col_a, 1.0 - _ss(0.026, 0.026 + e * 1.5, edge))
	var d := _edge(x, y, cell)
	var h := _tile_h(d, 2.5, 3.0)
	c *= 1.0 + (_hash(cx, cy) - 0.5) * 0.03 + (_nz(x, y) - 0.5) * 0.025
	o_c = c.lerp(Color(0.62, 0.6, 0.55), 1.0 - h)
	o_r = lerpf(0.85, 0.48, h)  # cement tile: satin, not mirror
	o_h = h


# ---------------------------------------------------------------------------------------------
# Pedra portuguesa: 20 x 20 stones per repeat, black and white waves (Copacabana).
# ---------------------------------------------------------------------------------------------

func _pedra_portuguesa(x: int, y: int) -> void:
	var cell := N / 20.0
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var wave := (cy + 0.5) / 20.0 * 4.0 + 0.62 * sin(TAU * (cx + 0.5) / 20.0 * 2.0)
	var white := int(floor(wave)) % 2 == 0
	var fx := fposmod(x + 0.5, cell) / cell - 0.5
	var fy := fposmod(y + 0.5, cell) / cell - 0.5
	# rounded stone: superellipse distance, domed
	var q := pow(absf(fx) * 2.0, 3.2) + pow(absf(fy) * 2.0, 3.2)
	var stone := 1.0 - _ss(0.82, 0.96, q)
	var dome := clampf(1.0 - q, 0.0, 1.0)
	var tone := 1.0 + (_hash(cx, cy) - 0.5) * 0.18 + (_nz2(x * 2, y * 2) - 0.5) * 0.1
	var c := (Color(0.9, 0.89, 0.85) if white else Color(0.13, 0.13, 0.14)) * tone
	o_c = Color(0.46, 0.44, 0.41).lerp(c, stone)
	o_r = lerpf(0.9, 0.6, stone)
	o_h = stone * (0.82 + dome * 0.18)


# ---------------------------------------------------------------------------------------------
# Tatame EVA: 2 x 2 mats of 4 colours, grooved edge, fine dotted emboss.
# ---------------------------------------------------------------------------------------------

func _tatame(x: int, y: int) -> void:
	var cell := N / 2.0
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var cols := [Color(0.30, 0.58, 0.88), Color(0.98, 0.80, 0.25), Color(0.92, 0.38, 0.34), Color(0.42, 0.74, 0.45)]
	var base: Color = cols[(cy % 2) * 2 + (cx % 2)]
	var d := _edge(x, y, cell)
	var h := _tile_h(d, 5.0, 6.0)
	var dots := 32.0
	var dc := N / dots
	var px := fposmod(x + 0.5, dc) / dc - 0.5
	var py := fposmod(y + 0.5, dc) / dc - 0.5
	var bump := 1.0 - _ss(0.18, 0.34, Vector2(px, py).length())
	var c := base * (0.96 + bump * 0.05)
	c *= 1.0 + (_nz(x, y) - 0.5) * 0.03
	o_c = (base * 0.62).lerp(c, h)
	o_r = 0.78
	o_h = h * (0.9 + bump * 0.1)


# ---------------------------------------------------------------------------------------------
# Portuguese azulejo wall panels: 4 x 4 square tiles per repeat, each a blue-and-white motif.
# ---------------------------------------------------------------------------------------------

func _azulejo_portugues(x: int, y: int, ink := Color(0.10, 0.27, 0.60), white := Color(0.96, 0.96, 0.93)) -> void:
	var cell := N / 4.0
	var cx := int(floor((x + 0.5) / cell))
	var cy := int(floor((y + 0.5) / cell))
	var u := fposmod(x + 0.5, cell) / cell
	var v := fposmod(y + 0.5, cell) / cell
	var mu := u
	var mv := v
	# motif drawn in the quarter nearest the tile centre, mirrored: 4-fold symmetric flower + corner leaves
	if mu > 0.5:
		mu = 1.0 - mu
	if mv > 0.5:
		mv = 1.0 - mv
	var e := 1.4 / cell
	var p := Vector2(0.5 - mu, 0.5 - mv)  # offset from the tile centre
	var r := p.length()
	var ang := atan2(p.y, p.x)
	var c := white
	# central flower: a disc + 8 petals
	var petals := 0.16 + 0.07 * absf(cos(ang * 4.0))
	c = c.lerp(ink, 1.0 - _ss(petals - e, petals + e, r))
	c = c.lerp(white, 1.0 - _ss(0.045 - e, 0.045 + e, r))
	# ring and four corner quarter-circles
	c = c.lerp(ink, _band(r, 0.255, 0.285, e))
	var dc := Vector2(mu, mv).length()
	c = c.lerp(ink, _band(dc, 0.0, 0.2, e))
	c = c.lerp(white, _band(dc, 0.08, 0.125, e))
	# thin frame at the tile border
	var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
	c = c.lerp(ink, 1.0 - _ss(0.018, 0.018 + e * 1.5, edge))
	var h := _tile_h(_edge(x, y, cell), 2.5, 3.0)
	c *= 1.0 + (_hash(cx, cy) - 0.5) * 0.02
	o_c = Color(0.78, 0.78, 0.76).lerp(c, h)
	o_r = lerpf(0.8, 0.2, h)  # glazed
	o_h = h


# ---------------------------------------------------------------------------------------------
# Epoxy workshop floor: light grey, glossy, one expansion joint each way; optional linear drain grate.
# ---------------------------------------------------------------------------------------------

func _epoxi(x: int, y: int, grate: bool) -> void:
	var base := Color(0.74, 0.76, 0.78) * (1.0 + (_nz(x, y) - 0.5) * 0.05)  # faint trowel cloudiness, no spots
	var h := 1.0
	var c := base
	var r := 0.12
	# thin saw-cut joints at the repeat edge (wraps, so they meet the neighbouring repeat)
	var jx := minf(float(x), float(N - x))
	var jy := minf(float(y), float(N - y))
	var jd := minf(jx, jy)
	var joint := 1.0 - _ss(1.0, 3.5, jd)
	c = c.lerp(Color(0.52, 0.54, 0.57), joint * 0.8)
	h -= joint * 0.5
	r = lerpf(r, 0.5, joint)
	if grate:
		# drain strip across the middle: dark steel frame, recessed slotted grate
		var dy := absf(y - N * 0.5)
		var inside := 1.0 - _ss(33.0, 36.0, dy)
		var slot_x := fposmod(x + 0.5, 28.0)
		var slot := _ss(5.0, 7.0, slot_x) * (1.0 - _ss(19.0, 21.0, slot_x)) * (1.0 - _ss(22.0, 25.0, dy))
		var frame := inside * (1.0 - _ss(25.0, 28.0, dy)) * 0.0 + (_ss(24.0, 26.0, dy) * inside)
		var metal := Color(0.45, 0.47, 0.5)
		var gc := metal.lerp(Color(0.04, 0.04, 0.05), slot)
		c = c.lerp(gc, inside)
		r = lerpf(r, lerpf(0.4, 0.8, slot), inside)
		h = lerpf(h, 0.35 if slot > 0.5 else 0.55, inside)
		o_a = 1.0 - inside * (0.55 * slot + 0.2) - frame * 0.1 * 0.0
	o_c = c
	o_r = r
	o_h = h
