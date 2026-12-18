extends SceneTree
## Bakes the 15 billiard-ball textures for the antenna tips (antena_bola1..15): equirectangular
## 512 x 256 maps in the mapping the Blender `vivi_acc` ball uses (row 0 = +Z pole, u = atan2(y, x)
## / TAU + 0.5, Blender axes). Solids 1-7, the black 8, stripes 9-15 (band around the X axis), a white
## circle with a crisp Rubik bold number facing forward and a little up, and a second
## one on the opposite side, like a real ball.
##   bash tools/gpc/qa/godot.sh --fixed-fps 60 --resolution 640x360 -s res://tools/gen/bake_billiard_balls.gd
## -> assets/models/accessories/billiard/bola_<n>.png (Blender embeds them in the glbs).

const OUT := "res://assets/models/accessories/billiard/"
const W := 512
const H := 256
const GLYPH := 128
const COLORS := [
	Color(0.98, 0.78, 0.12), Color(0.16, 0.36, 0.86), Color(0.9, 0.18, 0.17), Color(0.46, 0.24, 0.72),
	Color(0.99, 0.5, 0.12), Color(0.1, 0.58, 0.32), Color(0.56, 0.14, 0.16), Color(0.07, 0.07, 0.09),
]
const IVORY := Color(0.98, 0.96, 0.9)
const INK := Color(0.07, 0.07, 0.09)
const CIRCLE := 0.46      ## rad: angular radius of the number circle (big: the tip is small on screen)
const STRIPE := 0.52      ## |d.x| below this is the coloured band on 9-15 (about 31 degrees each side)
const GLYPH_FILL := 0.74  ## the glyph square spans this much of the circle's width

var _vp: SubViewport
var _label: Label


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_vp = SubViewport.new()
	_vp.size = Vector2i(GLYPH, GLYPH)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var font := FontVariation.new()
	font.base_font = load("res://assets/skins/hd/fonts/rubik/Rubik-Variable.ttf")
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	_label = Label.new()
	_label.add_theme_font_override(&"font", font)
	_label.add_theme_color_override(&"font_color", Color.WHITE)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.size = Vector2(GLYPH, GLYPH)
	_vp.add_child(_label)
	for n in range(1, 16):
		_label.text = str(n)
		_label.add_theme_font_size_override(&"font_size", 104 if n < 10 else 84)
		for i in 4:
			await process_frame
		var glyph := _vp.get_texture().get_image()
		glyph.convert(Image.FORMAT_RGBAF)
		_bake(n, glyph).save_png(OUT + "bola_%d.png" % n)
		print("baked ", n)
	quit()


## Bilinear alpha of the glyph at uv (0..1, y down); 0 outside.
func _glyph_a(g: Image, uv: Vector2) -> float:
	var p := uv * GLYPH - Vector2(0.5, 0.5)
	if p.x < -1.0 or p.y < -1.0 or p.x > GLYPH or p.y > GLYPH:
		return 0.0
	var x0 := floori(p.x)
	var y0 := floori(p.y)
	var f := p - Vector2(x0, y0)
	var a := 0.0
	for dy in 2:
		for dx in 2:
			var x := x0 + dx
			var y := y0 + dy
			if x < 0 or y < 0 or x >= GLYPH or y >= GLYPH:
				continue
			a += g.get_pixel(x, y).a * (f.x if dx else 1.0 - f.x) * (f.y if dy else 1.0 - f.y)
	return a


func _bake(n: int, glyph: Image) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	var col: Color = COLORS[(n - 1) % 8]
	var striped := n > 8
	# the number faces forward (Blender tip space: +Y front, +Z up), tilted 20 deg up, so the coil enters
	# the ball underneath on plain colour (the stripe on 9-15), never on a number
	var nrm := Vector3(0, cos(deg_to_rad(20.0)), sin(deg_to_rad(20.0)))
	var up := (Vector3(0, 0, 1) - nrm * nrm.z).normalized()
	var right := up.cross(nrm)
	var tan_r := tan(CIRCLE)
	var aa := PI / H  # one texel in radians: the edge softness
	for y in H:
		var th := (y + 0.5) / H * PI
		for x in W:
			var ph := ((x + 0.5) / W - 0.5) * TAU
			var d := Vector3(sin(th) * cos(ph), sin(th) * sin(ph), cos(th))
			var c := col
			if striped:
				c = IVORY.lerp(col, clampf((STRIPE - absf(d.x)) / aa + 0.5, 0.0, 1.0))
			for side: float in [1.0, -1.0]:
				var nn := nrm * side
				var cosa := d.dot(nn)
				if cosa < cos(CIRCLE + aa * 2.0):
					continue
				var ang := acos(clampf(cosa, -1.0, 1.0))
				c = c.lerp(IVORY, clampf((CIRCLE - ang) / aa + 0.5, 0.0, 1.0))
				# gnomonic projection on the circle's plane -> glyph square (mirrored on the back one)
				var rr := right * side
				var p := Vector2(d.dot(rr), d.dot(up)) / cosa / tan_r  # -1..1 across the circle
				var guv := Vector2(p.x, -p.y) / GLYPH_FILL * 0.5 + Vector2(0.5, 0.5)
				c = c.lerp(INK, _glyph_a(glyph, guv))
			img.set_pixel(x, y, c)
	return img
