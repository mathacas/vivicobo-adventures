extends SceneTree
## Copies CC0 photo floor sets (ambientCG / Poly Haven, 1K JPG) into assets/textures/floors/<id>/ and
## stylises them for the cozy diorama look: denoise (soft blur mix), lower contrast around the mean,
## warmer/simpler colour, slightly flatter normals, roughness tweak. Missing AO is generated as a
## cavity map from the displacement (height minus its wide blur). All blurs run on a 3x3 tiled copy so
## the result stays seamless. Prints a seam score (edge-column diff / mean neighbour diff, ~1 = seamless)
## and writes 3x3 tile previews to prev=<abs dir>.
## Run: "$GODOT" --headless --path . -s res://tools/gen/stylize_photo_floors.gd -- src=<abs dl dir> prev=<abs dir> [marble=marble_01|floor_tiles_02]
## Only image files are read from src (it is untrusted downloaded data).

## id -> [source folder, albedo, normal (GL), rough, ao or "" (generate), height or ""]
const SETS := {
	"taco_foto": ["WoodFloor070", "WoodFloor070_1K-JPG_Color.jpg", "WoodFloor070_1K-JPG_NormalGL.jpg", "WoodFloor070_1K-JPG_Roughness.jpg", "", "WoodFloor070_1K-JPG_Displacement.jpg"],
	"cimento_queimado_foto": ["Concrete034", "Concrete034_1K-JPG_Color.jpg", "Concrete034_1K-JPG_NormalGL.jpg", "Concrete034_1K-JPG_Roughness.jpg", "", "Concrete034_1K-JPG_Displacement.jpg"],
	"terracota_foto": ["brown_floor_tiles", "brown_floor_tiles_diff_1k.jpg", "brown_floor_tiles_nor_gl_1k.jpg", "brown_floor_tiles_rough_1k.jpg", "brown_floor_tiles_ao_1k.jpg", ""],
	"marmore_foto": ["MARBLE", "%s_diff_1k.jpg", "%s_nor_gl_1k.jpg", "%s_rough_1k.jpg", "%s_ao_1k.jpg", ""],
	"vinil_foto": ["linoleum_brown", "linoleum_brown_diff_1k.jpg", "linoleum_brown_nor_gl_1k.jpg", "linoleum_brown_rough_1k.jpg", "linoleum_brown_ao_1k.jpg", ""],
}

## id -> style: contrast (x around mean), sat, warm (rgb mult), denoise (0..1 blur mix),
## gain (brightness), nflat (normal flatten 0..1), rough_mul, rough_add, ao_k (AO strength)
const STYLE := {
	"taco_foto": {"contrast": 0.78, "gain": 1.15, "sat": 0.92, "warm": Color(1.04, 1.0, 0.94), "denoise": 0.5, "nflat": 0.2, "rough_mul": 1.0, "rough_add": 0.0, "ao_k": 3.0},
	"cimento_queimado_foto": {"contrast": 0.55, "sat": 0.5, "warm": Color(1.05, 1.02, 0.95), "denoise": 0.75, "nflat": 0.55, "rough_mul": 0.55, "rough_add": 0.05, "ao_k": 2.0},
	"terracota_foto": {"contrast": 0.8, "sat": 0.95, "warm": Color(1.03, 1.0, 0.96), "denoise": 0.4, "nflat": 0.15, "rough_mul": 1.0, "rough_add": 0.0, "ao_k": 0.0},
	"marmore_foto": {"contrast": 0.85, "sat": 0.85, "warm": Color(1.03, 1.01, 0.97), "denoise": 0.3, "nflat": 0.2, "rough_mul": 0.8, "rough_add": 0.0, "ao_k": 0.0},
	"vinil_foto": {"contrast": 0.8, "sat": 0.9, "warm": Color(1.03, 1.0, 0.96), "denoise": 0.5, "nflat": 0.3, "rough_mul": 0.9, "rough_add": 0.0, "ao_k": 0.0},
}

var src := ""
var prev := ""
var marble := "marble_01"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("src="):
			src = a.substr(4)
		elif a.begins_with("prev="):
			prev = a.substr(5)
		elif a.begins_with("marble="):
			marble = a.substr(7)
	if prev != "":
		DirAccess.make_dir_recursive_absolute(prev)
		for m in ["marble_01", "floor_tiles_02"]:
			var c := _load(src + "/" + m + "/" + m + "_diff_1k.jpg")
			if c:
				_preview(c, prev + "/cand_" + m + ".png")
	for id: String in SETS:
		_make(id)
	quit()


func _load(path: String) -> Image:
	var img := Image.load_from_file(path)
	if img == null:
		push_error("missing " + path)
		return null
	img.convert(Image.FORMAT_RGB8)
	return img


func _make(id: String) -> void:
	var s: Array = SETS[id].duplicate()
	if s[0] == "MARBLE":
		s[0] = marble
		for i in range(1, 5):
			s[i] = s[i] % marble
	var st: Dictionary = STYLE[id]
	var base: String = src + "/" + s[0] + "/"
	var out := ProjectSettings.globalize_path("res://assets/textures/floors/" + id + "/")
	DirAccess.make_dir_recursive_absolute(out)
	var alb := _load(base + s[1])
	var nor := _load(base + s[2])
	var rough := _load(base + s[3])
	print("%s <- %s  seam albedo %.2f" % [id, s[0], _seam(alb)])
	_stylise_albedo(alb, st)
	_flatten_normal(nor, st.nflat)
	_adjust_rough(rough, st.rough_mul, st.rough_add)
	var ao: Image
	if s[4] != "":
		ao = _load(base + s[4])
	elif s[5] != "":
		ao = _cavity_ao(_load(base + s[5]), st.ao_k)
	else:
		ao = Image.create(alb.get_width(), alb.get_height(), false, Image.FORMAT_RGB8)
		ao.fill(Color.WHITE)
	print("   seam after: albedo %.2f normal %.2f" % [_seam(alb), _seam(nor)])
	alb.save_jpg(out + "albedo.jpg", 0.92)
	nor.save_jpg(out + "normal.jpg", 0.95)
	rough.save_jpg(out + "rough.jpg", 0.9)
	ao.save_jpg(out + "ao.jpg", 0.9)
	if prev != "":
		_preview(alb, prev + "/tile3x3_" + id + ".png")


## Blur that wraps around (blur a 3x3 tiled copy, crop the centre). f = downscale factor.
func _wrap_blur(img: Image, f: int) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var big := Image.create(w * 3, h * 3, false, img.get_format())
	for y in 3:
		for x in 3:
			big.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(x * w, y * h))
	big.resize(w * 3 / f, h * 3 / f, Image.INTERPOLATE_BILINEAR)
	big.resize(w * 3, h * 3, Image.INTERPOLATE_CUBIC)
	return big.get_region(Rect2i(w, h, w, h))


func _stylise_albedo(img: Image, st: Dictionary) -> void:
	var soft := _wrap_blur(img, 3)
	var d := img.get_data()
	var b := soft.get_data()
	var n := d.size() / 3
	var mean := Vector3.ZERO
	for i in n:
		mean += Vector3(d[i * 3], d[i * 3 + 1], d[i * 3 + 2])
	mean /= float(n) * 255.0
	var k: float = st.contrast
	var sat: float = st.sat
	var warm: Color = st.warm
	var dn: float = st.denoise
	for i in n:
		var c := Vector3(d[i * 3], d[i * 3 + 1], d[i * 3 + 2]) / 255.0
		var cb := Vector3(b[i * 3], b[i * 3 + 1], b[i * 3 + 2]) / 255.0
		c = c.lerp(cb, dn)
		c = mean + (c - mean) * k
		var l := c.dot(Vector3(0.299, 0.587, 0.114))
		c = Vector3(l, l, l).lerp(c, sat)
		c *= Vector3(warm.r, warm.g, warm.b) * float(st.get("gain", 1.0))
		d[i * 3] = clampi(roundi(c.x * 255.0), 0, 255)
		d[i * 3 + 1] = clampi(roundi(c.y * 255.0), 0, 255)
		d[i * 3 + 2] = clampi(roundi(c.z * 255.0), 0, 255)
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d)


func _flatten_normal(img: Image, t: float) -> void:
	var d := img.get_data()
	for i in d.size() / 3:
		var v := Vector3(d[i * 3], d[i * 3 + 1], d[i * 3 + 2]) / 127.5 - Vector3.ONE
		v = v.lerp(Vector3(0, 0, 1), t).normalized()
		d[i * 3] = clampi(roundi((v.x + 1.0) * 127.5), 0, 255)
		d[i * 3 + 1] = clampi(roundi((v.y + 1.0) * 127.5), 0, 255)
		d[i * 3 + 2] = clampi(roundi((v.z + 1.0) * 127.5), 0, 255)
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d)


func _adjust_rough(img: Image, mul: float, add: float) -> void:
	if mul == 1.0 and add == 0.0:
		return
	var d := img.get_data()
	for i in d.size():
		d[i] = clampi(roundi(d[i] * mul + add * 255.0), 0, 255)
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d)


## AO = 1 - k * max(0, wide_blur(height) - height): crevices (below their surroundings) darken.
func _cavity_ao(hgt: Image, k: float) -> Image:
	var wide := _wrap_blur(hgt, 24)
	var d := hgt.get_data()
	var b := wide.get_data()
	for i in d.size() / 3:
		var cav := maxf(0.0, (b[i * 3] - d[i * 3]) / 255.0)
		var v := clampi(roundi(255.0 * clampf(1.0 - k * cav, 0.45, 1.0)), 0, 255)
		d[i * 3] = v
		d[i * 3 + 1] = v
		d[i * 3 + 2] = v
	hgt.set_data(hgt.get_width(), hgt.get_height(), false, Image.FORMAT_RGB8, d)
	return hgt


## Seam score: mean |first col - last col| (and rows) over mean |neighbour col diff|. ~1 = seamless.
func _seam(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var edge := 0.0
	var inner := 0.0
	for y in h:
		edge += _diff(img.get_pixel(0, y), img.get_pixel(w - 1, y))
		inner += _diff(img.get_pixel(w / 2, y), img.get_pixel(w / 2 - 1, y))
	for x in w:
		edge += _diff(img.get_pixel(x, 0), img.get_pixel(x, h - 1))
		inner += _diff(img.get_pixel(x, h / 2), img.get_pixel(x, h / 2 - 1))
	return edge / maxf(inner, 0.0001)


func _diff(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _preview(img: Image, path: String) -> void:
	var t := img.duplicate() as Image
	t.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	var p := Image.create(768, 768, false, Image.FORMAT_RGB8)
	for y in 3:
		for x in 3:
			p.blit_rect(t, Rect2i(0, 0, 256, 256), Vector2i(x * 256, y * 256))
	p.save_png(path)
