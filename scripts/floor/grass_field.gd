class_name GrassField
extends MultiMeshInstance3D
## Grass blades over a grass FloorPatch (its child). Tufts are placed once; their height comes
## from the patch mask's A channel in the shader (grass_blades.gdshader), so mowing only edits
## the mask. Blades under the node in group "robot" squash down and spring back after it.

const SHADER := preload("res://assets/shaders/grass_blades.gdshader")

## Tufts per square meter.
@export var density := 700.0
## Height (m) of a tuft at mask A = 1.
@export var max_height := 0.15

const BLADES_PER_TUFT := 4
## Uncut grass grows this much taller than the mask height (share; grass_blades tall_boost).
const TALL_BOOST := 0.4
## Blade half width at its widest, as a share of the tuft height.
const BLADE_W := 0.045

var patch: FloorPatch
var _mat: ShaderMaterial
var _robot: Node3D
var _edges_cut := false
## Robot trail (= grass_blades.gdshader TRAIL_LEN): TRAIL_LEN * TRAIL_STEP s covers the spring-back.
const TRAIL_LEN := 24
const TRAIL_STEP := 0.06
var _trail := PackedVector3Array()
var _trail_head := 0
var _trail_last := -100.0
var _clock := 0.0


## Grass where the robot can never drive (FloorPatch._unreach: the band along walls and the deck
## edge, set by the level's reach map) starts mown: the mower can't get there, and tall blades left
## standing at the edges looked bad (human: "não consigo cortar de jeito nenhum"). Those texels
## are not counted in the patch's progress anyway. Runs once, as soon as the map exists.
func _cut_unreachable() -> void:
	_edges_cut = true
	var img := patch._img
	var w := patch._res.x
	for y in patch._res.y:
		for x in w:
			if patch._unreach[y * w + x] == 1:
				var c := img.get_pixel(x, y)
				if c.a > FloorPatch.GRASS_CUT:
					c.a = FloorPatch.GRASS_CUT
					img.set_pixel(x, y, c)
	patch._dirty_tex = true
## Shared wind / variation noise (same settings as Vivicos Tennis grass_carpet.tres). The floor
## under the grass uses it too, so the colour patches line up.
static var wind_noise: NoiseTexture2D


static func noise_texture() -> NoiseTexture2D:
	if wind_noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.01
		wind_noise = NoiseTexture2D.new()
		wind_noise.width = 256
		wind_noise.height = 256
		wind_noise.seamless = true
		wind_noise.generate_mipmaps = true
		wind_noise.noise = n
	return wind_noise


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"mask_tex", patch.mask_texture())
	_mat.set_shader_parameter(&"mask_origin", Vector2(patch.global_position.x - patch.size.x * 0.5,
		patch.global_position.z - patch.size.y * 0.5))
	_mat.set_shader_parameter(&"mask_size", patch.size)
	_mat.set_shader_parameter(&"wind_noise", noise_texture())
	_mat.set_shader_parameter(&"tall_boost", TALL_BOOST)
	_trail.resize(TRAIL_LEN)
	_trail.fill(Vector3(0.0, 0.0, -1000.0))
	_mat.set_shader_parameter(&"trail", _trail)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build()


func _process(delta: float) -> void:
	_clock += delta
	if not _edges_cut and not patch._unreach.is_empty():
		_cut_unreachable()
	if _robot == null or not is_instance_valid(_robot):
		_robot = get_tree().get_first_node_in_group(&"robot")
	if _robot:
		_update_trail(_robot.global_position)


## Where the robot has been lately (x, z, time): the shader squashes the blades under it and lets
## them spring back up from the moment it left (grass_blades.gdshader trail). The newest slot follows
## the robot every frame; a new slot starts every TRAIL_STEP seconds.
func _update_trail(p: Vector3) -> void:
	var now := _clock
	if now - _trail_last >= TRAIL_STEP:
		_trail_last = now
		_trail_head = (_trail_head + 1) % TRAIL_LEN
	_trail[_trail_head] = Vector3(p.x, p.z, now)
	_mat.set_shader_parameter(&"trail", _trail)
	_mat.set_shader_parameter(&"trail_now", now)


func _build() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _tuft_mesh()
	var count := int(patch.size.x * patch.size.y * density)
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = patch.dirt_seed * 31
	for i in count:
		var pos := Vector3(rng.randf_range(-0.5, 0.5) * patch.size.x, 0.0, rng.randf_range(-0.5, 0.5) * patch.size.y)
		var s := max_height * rng.randf_range(0.7, 1.15)
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3(s, s, s)), pos))
		mm.set_instance_custom_data(i, Color(0.0, float(rng.randi() % 2), rng.randf(), 0.0))
	multimesh = mm
	custom_aabb = AABB(Vector3(-patch.size.x * 0.5, 0.0, -patch.size.y * 0.5), Vector3(patch.size.x, max_height * 1.3 * (1.0 + TALL_BOOST), patch.size.y))


## A tuft of BLADES geometry (no alpha cutout: smooth edges with MSAA): 1 unit tall, root at the
## origin. Each blade is narrow at the base, widest a bit below the middle, pointed at the tip,
## and curves outward. UV.y = 1 at the root, 0 at the tip (the shader's gradient).
func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# [height t, half width (share of BLADE_W)]
	var profile := [[0.0, 0.95], [0.3, 1.0], [0.55, 0.78], [0.8, 0.4], [1.0, 0.0]]  # stylized: wide base, fattest low, pointed tip
	for b in BLADES_PER_TUFT:
		var yaw := TAU * b / BLADES_PER_TUFT + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := out.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		var root := out * rng.randf_range(0.0, 0.12)
		var h := rng.randf_range(0.75, 1.0)
		var lean := rng.randf_range(0.15, 0.4)
		var w := BLADE_W * rng.randf_range(0.8, 1.2)
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		var prev_v := 1.0
		for i in profile.size():
			var t: float = profile[i][0]
			var c := root + Vector3.UP * t * h + out * lean * t * t
			var hw: float = profile[i][1] * w
			var l := c - side * hw
			var r := c + side * hw
			var v := 1.0 - t
			if i > 0:
				for q in [[prev_l, 0.0, prev_v], [prev_r, 1.0, prev_v], [r, 1.0, v], [prev_l, 0.0, prev_v], [r, 1.0, v], [l, 0.0, v]]:
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(q[1], q[2]))
					st.add_vertex(q[0])
			prev_l = l
			prev_r = r
			prev_v = v
	return st.commit()
