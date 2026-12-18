class_name BoxStage
extends SubViewportContainer
## The 3D box of the gacha opening (DS: gacha_reveal): the real model (assets/models/props/caixa_*.glb, 12 cm, origin at the bottom
## centre, front +Z, a "Lid" node pivoting at the lid's bottom centre, Pro Max has an emissive "Seam") on its own transparent world.
## Everything the opening animates is a plain property (tweened from GachaReveal._play with Disney easing):
## shake (anticipation), squash (x/z width, y height, from the base), lid_lift / lid_spin (the pop), seam glow, light flash, confetti.

const MODELS := {
	&"caixinha": "res://assets/models/props/caixa_basica.glb",
	&"premium": "res://assets/models/props/caixa_plus.glb",
	&"dourada": "res://assets/models/props/caixa_promax.glb",
}
const SIZE := Vector2(900.0, 720.0)
const LIFT_M := 0.12      ## m the lid rises at lid_lift = 1
const CAM_DIST := 0.72

var shake := 0.0          ## anticipation amplitude 0..2 (stronger per tier)
var squash := Vector2.ONE:  ## (width, height) scale from the base
	set(v):
		squash = v
		if _pivot:
			_pivot.scale = Vector3(v.x, v.y, v.x)
var lid_lift := 0.0:      ## 0 shut .. 1 up (overshoots past 1)
	set(v):
		lid_lift = v
		_apply_lid()
var lid_spin := 0.0:      ## radians around the vertical axis
	set(v):
		lid_spin = v
		_apply_lid()
var glow := 0.0:          ## the seam / inner light 0..1
	set(v):
		glow = v
		if _seam_mat:
			_seam_mat.emission_energy_multiplier = 0.4 + v * 5.0
		if _light:
			_light.light_energy = clampf(v, 0.0, 1.5) * 0.35

var tier: StringName = &"caixinha"
var lid: Node3D
var _pivot: Node3D
var _seam_mat: StandardMaterial3D
var _light: OmniLight3D
var _lid_y0 := 0.0
var _confetti: CPUParticles3D
var _t := 0.0


func _init(t: StringName = &"caixinha") -> void:
	tier = t
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = HudStyle.LAVENDER
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 28, 0)
	key.light_color = Color(1.0, 0.91, 0.77)
	key.light_energy = 1.2
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 205, 0)
	rim.light_color = Color(0.75, 0.89, 1.0)
	rim.light_energy = 0.7
	vp.add_child(rim)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	var scene := load(MODELS.get(t, MODELS[&"caixinha"])) as PackedScene
	if scene:
		var model := scene.instantiate() as Node3D
		_pivot.add_child(model)
		lid = model.find_child("Lid", true, false) as Node3D
		if lid:
			_lid_y0 = lid.position.y
		var seam := model.find_child("Seam", true, false) as MeshInstance3D
		if seam:
			var m := seam.get_active_material(0)
			if m is StandardMaterial3D:
				_seam_mat = (m as StandardMaterial3D).duplicate()
				seam.set_surface_override_material(0, _seam_mat)
	_light = OmniLight3D.new()  # the light that leaks from the gap, then bursts when the lid is off
	_light.position = Vector3(0.0, 0.1, 0.0)
	_light.omni_range = 0.9
	_light.light_energy = 0.0
	vp.add_child(_light)
	_confetti = CPUParticles3D.new()
	_confetti.position = Vector3(0.0, 0.12, 0.0)
	_confetti.emitting = false
	_confetti.one_shot = true
	_confetti.explosiveness = 0.95
	_confetti.lifetime = 1.5
	_confetti.direction = Vector3(0, 1, 0)
	_confetti.spread = 55.0
	_confetti.initial_velocity_min = 0.7
	_confetti.initial_velocity_max = 1.5
	_confetti.gravity = Vector3(0, -1.7, 0)
	_confetti.angular_velocity_min = -540.0
	_confetti.angular_velocity_max = 540.0
	_confetti.scale_amount_min = 0.7
	_confetti.scale_amount_max = 1.3
	var quad := QuadMesh.new()
	quad.size = Vector2(0.0055, 0.009)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.vertex_color_use_as_albedo = true
	qm.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = qm
	_confetti.mesh = quad
	vp.add_child(_confetti)
	var cam := Camera3D.new()
	cam.fov = 28.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 0.14 + CAM_DIST * sin(deg_to_rad(16.0)), CAM_DIST * cos(deg_to_rad(16.0))), Vector3(0.0, 0.14, 0.0))
	glow = 0.0


func _apply_lid() -> void:
	if lid == null:
		return
	lid.position.y = _lid_y0 + lid_lift * LIFT_M
	lid.rotation.y = lid_spin
	lid.rotation.x = -sin(clampf(lid_lift, 0.0, 1.0) * PI) * 0.35  # tilts as it leaves, settles level on top of its arc


func _process(delta: float) -> void:
	_t += delta
	if _pivot == null:
		return
	# anticipation: the whole box rattles, faster and wider the more `shake` (never linear: an ease from the tween drives the amplitude)
	_pivot.rotation.z = sin(_t * 58.0) * shake * 0.075
	_pivot.rotation.x = sin(_t * 41.0 + 1.0) * shake * 0.03
	_pivot.position.x = sin(_t * 47.0) * shake * 0.006


## The pop's light and confetti, scaled by the rarity drawn (count: 12 comum .. 48 lendário).
func burst(color: Color, count: int) -> void:
	var g := Gradient.new()
	g.set_color(0, color)
	g.add_point(0.35, Color.WHITE)
	g.add_point(0.65, color.lightened(0.35))
	g.set_color(g.get_point_count() - 1, HudStyle.PEACH)
	_confetti.color_initial_ramp = g
	_confetti.amount = maxi(count * 2, 24)
	_confetti.restart()
	_confetti.emitting = true
	_light.light_color = color.lightened(0.3)
	var tw := create_tween()
	tw.tween_property(self, ^"glow", 1.0 + count * 0.01, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, ^"glow", 0.25, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
