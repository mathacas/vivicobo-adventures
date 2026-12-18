class_name ThinnerFX
extends Node3D
## Thinner effect, the solvent's counterpart of SoapBubbles (human: "algum efeito pro thinner, assim
## como a gente tem as bolhas do sabão"; then "deixa só os vaporzinho": no paint bubbles). While mopping
## with thinner and moving, faint wisps rise and curl from the wet rim around the robot: a few anywhere,
## many over paint, tinted by it. A pool, top-level (world space); a slot is reused only once it faded.
##   feed(pos, active, speed_k, patch, delta)   patch = FloorPatch under the robot (or null)

const FUMES := 36
const RIM := 0.2  ## m: where the paint is probed, just outside the brush (under it, it is already gone)
const PROBES := 8
const FUME_TINT := Color(1.0, 0.86, 0.72)  # warm, close to the thinner's orange (DirtKinds.PRODUCTS)

var _over := 0.0  ## 0..1 smoothed: paint at the rim
var _paint_col := Color(0.92, 0.16, 0.14)
var _fume_acc := 0.0
var _rng := RandomNumberGenerator.new()

var _fume: Array[MeshInstance3D] = []
var _f_life := PackedFloat32Array()
var _f_age := PackedFloat32Array()
var _f_size := PackedFloat32Array()
var _f_rise := PackedFloat32Array()
var _f_base: Array[Vector3] = []


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var sh := load("res://assets/shaders/thinner_fume.gdshader") as Shader
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.center_offset = Vector3(0, 0.5, 0)  # grows up from its base
	for i in FUMES:
		var m := MeshInstance3D.new()
		m.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter(&"seed", _rng.randf())
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_hide(m)  # created invisible: opacity 0, minimum scale
		_fume.append(m)
	_f_base.resize(FUMES)
	_f_life.resize(FUMES)
	_f_age.resize(FUMES)
	_f_size.resize(FUMES)
	_f_rise.resize(FUMES)


## Pool pattern (human): a slot is shown only after it is placed, at opacity 0 and minimum scale, and
## its tick fades/grows it in. physics_interpolation is on in the project: a slot moved to a new spot
## without reset_physics_interpolation() is drawn sliding over from where it last was, so every
## placement resets it.
func _show(m: MeshInstance3D, pos: Vector3) -> void:
	(m.material_override as ShaderMaterial).set_shader_parameter(&"fade", 0.0)
	m.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), pos)
	m.reset_physics_interpolation()
	m.visible = true


func _hide(m: MeshInstance3D) -> void:
	(m.material_override as ShaderMaterial).set_shader_parameter(&"fade", 0.0)
	m.scale = Vector3.ONE * 0.001
	m.visible = false


func feed(pos: Vector3, active: bool, speed_k: float, patch: FloorPatch, delta: float) -> void:
	var moving := active and speed_k > 0.08
	var paint := _probe(pos, patch) if moving else false
	_over = lerpf(_over, 1.0 if paint else 0.0, 1.0 - exp(-8.0 * delta))
	if moving:
		# the thinner softens what is stuck under the pad (StuckSpot: then Raspar lifts it fast)
		for s: StuckSpot in get_tree().get_nodes_in_group(StuckSpot.GROUP):
			if Vector2(s.global_position.x - pos.x, s.global_position.z - pos.z).length() < 0.17 + s.radius:
				s.soften()
		_fume_acc += lerpf(5.0, 22.0, _over) * delta
		while _fume_acc >= 1.0:
			_fume_acc -= 1.0
			_spawn_fume(pos)
	else:
		_fume_acc = 0.0
	_tick_fumes(delta)


## Paint at the rim around the robot (dried paint, stain_kind tinta_seca, or fresh); sets _paint_col.
func _probe(pos: Vector3, patch: FloorPatch) -> bool:
	if patch == null or patch.grass:
		return false
	var dried := patch.stain_kind == &"tinta_seca"
	var found := false
	for k in PROBES:
		var a := TAU * (float(k) + _rng.randf() * 0.5) / PROBES
		var p := pos + Vector3(cos(a), 0.0, sin(a)) * RIM
		var fresh := patch.paint_at(p)
		var amt := maxf(fresh, patch.sample(p).y) if dried else fresh
		if amt > 0.15:
			found = true
			_paint_col = patch.paint_color_at(p) if fresh > 0.15 else patch.paint_color
	return found


func _spawn_fume(pos: Vector3) -> void:
	var i := -1
	for k in FUMES:
		if _f_life[k] <= 0.0:
			i = k
			break
	if i < 0:
		return  # all busy: never yank one away
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(0.1, 0.22)
	_f_base[i] = pos + Vector3(cos(a) * r, 0.01, sin(a) * r)
	_f_size[i] = _rng.randf_range(0.05, 0.09) * lerpf(0.85, 1.2, _over)
	_f_rise[i] = _rng.randf_range(0.1, 0.2)
	_f_life[i] = _rng.randf_range(1.1, 1.9)
	_f_age[i] = 0.0
	var mat := _fume[i].material_override as ShaderMaterial
	# over paint the vapour carries a hint of the colour it is eating
	var tint := FUME_TINT.lerp(_paint_col.lerp(Color.WHITE, 0.45), _over * 0.6)
	mat.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	_show(_fume[i], _f_base[i])


func _tick_fumes(delta: float) -> void:
	for i in FUMES:
		if _f_life[i] <= 0.0:
			continue
		_f_age[i] += delta
		var t := _f_age[i] / _f_life[i]
		var m := _fume[i]
		if t >= 1.0:
			_f_life[i] = 0.0
			_hide(m)
			continue
		# ease-out rise (a quick lift that slows as it thins), a lazy sideways sway
		var up := 1.0 - pow(1.0 - t, 2.2)
		var sway := sin(_f_age[i] * 2.3 + float(i) * 1.7) * 0.025 * t
		m.global_position = _f_base[i] + Vector3(sway, up * _f_rise[i], sway * 0.6)
		# born squat and wide (overshoot), stretches tall as it rises, then spreads thin
		var u := clampf(t / 0.25, 0.0, 1.0)
		var grow := 1.0 + 2.70158 * pow(u - 1.0, 3.0) + 1.70158 * pow(u - 1.0, 2.0)
		var s := _f_size[i]
		m.scale = Vector3(s * grow * lerpf(1.1, 1.5, t), s * grow * lerpf(0.6, 2.1, up), 1.0)
		var mat := m.material_override as ShaderMaterial
		mat.set_shader_parameter(&"fade", smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.45, 1.0, t)))
		mat.set_shader_parameter(&"curl", sin(_f_age[i] * 1.3 + float(i)) * 0.5 * t)
