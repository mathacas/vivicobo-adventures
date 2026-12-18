extends SceneTree
## Generates assets/textures/floors/<id>/{albedo,normal,rough}.jpg for each id in SETS: CLEAN glazed tile sets
## (6 x 6 tiles per repeat, like Tiles141, so FloorPatch.checker_n = 6 still lines up). The kitchen
## floor must look clean when it is clean; dirt only comes from the FloorPatch dust/stain layers.
## Run: bash tools/gpc/qa/godot.sh --headless -s res://tools/gen/gen_clean_tiles.gd

const N := 1024
const TILES := 6.0
const GROUT_PX := 4.0  # total grout width in texels (half on each side of the tile edge)
const BEVEL_PX := 5.0  # soft glazed edge next to the grout
const SETS := {
	"cozinha_azulejo": [Color(0.90, 0.905, 0.915), Color(0.70, 0.705, 0.715)],
	"banheiro_azulejo": [Color(0.95, 0.955, 0.965), Color(0.86, 0.875, 0.89)],
}


func _initialize() -> void:
	for id: String in SETS:
		_make(id, SETS[id][0], SETS[id][1])
	quit()


func _make(id: String, tile_col: Color, grout_col: Color) -> void:
	var dir := ProjectSettings.globalize_path("res://assets/textures/floors/" + id + "/")
	DirAccess.make_dir_recursive_absolute(dir)
	var h := PackedFloat32Array()
	h.resize(N * N)
	var tone := PackedFloat32Array()
	tone.resize(N * N)
	var cell_px := N / TILES
	for y in N:
		for x in N:
			# distance (texels) to the nearest tile edge, seamless because the grid repeats exactly
			var fx := fposmod(x + 0.5, cell_px)
			var fy := fposmod(y + 0.5, cell_px)
			var d := minf(minf(fx, cell_px - fx), minf(fy, cell_px - fy))
			# height: 0 in the grout, 1 on the tile, soft bevel between
			var t := clampf((d - GROUT_PX * 0.5) / BEVEL_PX, 0.0, 1.0)
			h[y * N + x] = t * t * (3.0 - 2.0 * t)
			# tone: nearly flat per tile (+-1.2%) and a very soft sheen gradient (no spots, no stains)
			var cx := int(floor((x + 0.5) / cell_px))
			var cy := int(floor((y + 0.5) / cell_px))
			var r := fposmod(sin(cx * 12.9898 + cy * 78.233) * 43758.5453, 1.0)
			var grad := (fx / cell_px - 0.5) * 0.012 + (fy / cell_px - 0.5) * 0.008
			tone[y * N + x] = (r - 0.5) * 0.024 + grad
	var albedo := Image.create_empty(N, N, false, Image.FORMAT_RGB8)
	var rough := Image.create_empty(N, N, false, Image.FORMAT_L8)
	var normal := Image.create_empty(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var i := y * N + x
			var k := h[i]
			var c := grout_col.lerp(tile_col, k) + Color(tone[i], tone[i], tone[i], 0.0) * k
			albedo.set_pixel(x, y, Color(c.r, c.g, c.b))
			var rv := lerpf(0.78, 0.26, k)  # glossy glaze, matte grout
			rough.set_pixel(x, y, Color(rv, rv, rv))
			var l := h[y * N + posmod(x - 1, N)]
			var rr := h[y * N + posmod(x + 1, N)]
			var u := h[posmod(y - 1, N) * N + x]
			var dn := h[posmod(y + 1, N) * N + x]
			var s := 1.6
			var nx := -(rr - l) * s
			var ny := (dn - u) * s  # OpenGL convention: +Y is up in the image
			var n := Vector3(nx, ny, 1.0).normalized()
			normal.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	albedo.save_jpg(dir + "albedo.jpg", 0.97)
	normal.save_jpg(dir + "normal.jpg", 0.97)
	rough.save_jpg(dir + "rough.jpg", 0.97)
	print("OK ", dir)
