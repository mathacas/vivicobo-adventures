class_name Furniture
extends RefCounted
## Modular furniture helpers (pieces in assets/models/furniture/<id>.glb, robot.blend texts `vivi_furn` and
## `vivi_furn2`): per-level colour PALETTES applied by material ROLE, and the collision boxes of each piece.
## Level code builds the piece (TestRoom._furniture(id, pos, yaw, Furniture.shapes(id))) and then calls
## Furniture.apply_palette(body, Furniture.palette(&"rosa")) (or random_palette(rng) for variety).
##
## Pieces: sofa_1 (poltrona) / sofa_2 / sofa_3 / sofa_l (with a chaise toward +X), cama_solteiro / cama_casal /
## beliche (all beds raised: the frame's underside at BED_LIFT, the robot drives under them), plus the older
## sofa, cama, criado, rack, abajur, caixa_*. Godot piece space = Blender (x, z, -y): sofa backrest at -X,
## bed headboard at -Z.

const BED_LIFT := 0.17
## Blender material (glb surface resource_name) -> palette role.
const ROLES := {
	"Furn_mint": &"estofado", "Furn_yellow": &"almofada", "Furn_wood": &"madeira", "Furn_wood_dk": &"pes",
	"Furn_lilac": &"coberta", "Furn_lilac_lt": &"coberta_clara", "Furn_pink": &"travesseiro", "Furn_cream": &"colchao",
	"Furn_blanket": &"coberta", "Furn_blanket_fold": &"coberta_clara",  # the new beds (blanket mesh + turned-down band)
	"Furn_handle": &"puxador", "Furn_eletro": &"eletro", "Furn_eletro_tampo": &"eletro_tampo",  # no palette colour yet: they keep their own
}
## Palettes: role -> colour. Roles left out keep the piece's own colour.
const PALETTES := {
	&"menta": {&"estofado": Color(0.62, 0.8, 0.78), &"almofada": Color(0.98, 0.86, 0.62), &"madeira": Color(0.93, 0.8, 0.66),
		&"pes": Color(0.62, 0.45, 0.33), &"coberta": Color(0.74, 0.68, 0.96), &"coberta_clara": Color(0.86, 0.82, 1.0),
		&"travesseiro": Color(0.99, 0.8, 0.84), &"colchao": Color(0.98, 0.96, 0.92)},
	&"rosa": {&"estofado": Color(0.98, 0.7, 0.76), &"almofada": Color(0.99, 0.93, 0.8), &"madeira": Color(0.97, 0.88, 0.8),
		&"pes": Color(0.7, 0.5, 0.42), &"coberta": Color(0.98, 0.78, 0.6), &"coberta_clara": Color(1.0, 0.9, 0.78),
		&"travesseiro": Color(0.8, 0.9, 0.98), &"colchao": Color(0.99, 0.97, 0.94)},
	&"ceu": {&"estofado": Color(0.6, 0.75, 0.97), &"almofada": Color(0.99, 0.95, 0.85), &"madeira": Color(0.9, 0.86, 0.8),
		&"pes": Color(0.45, 0.42, 0.5), &"coberta": Color(0.7, 0.88, 0.74), &"coberta_clara": Color(0.85, 0.95, 0.86),
		&"travesseiro": Color(1.0, 0.86, 0.6), &"colchao": Color(0.97, 0.97, 0.99)},
	&"pessego": {&"estofado": Color(1.0, 0.72, 0.55), &"almofada": Color(0.75, 0.88, 0.8), &"madeira": Color(0.85, 0.66, 0.5),
		&"pes": Color(0.5, 0.34, 0.25), &"coberta": Color(0.95, 0.6, 0.62), &"coberta_clara": Color(1.0, 0.8, 0.78),
		&"travesseiro": Color(0.98, 0.95, 0.8), &"colchao": Color(0.98, 0.95, 0.9)},
	&"lavanda": {&"estofado": Color(0.72, 0.64, 0.94), &"almofada": Color(0.98, 0.82, 0.88), &"madeira": Color(0.96, 0.92, 0.88),
		&"pes": Color(0.58, 0.5, 0.62), &"coberta": Color(0.62, 0.82, 0.92), &"coberta_clara": Color(0.82, 0.92, 0.98),
		&"travesseiro": Color(1.0, 0.92, 0.66), &"colchao": Color(0.98, 0.96, 0.98)},
	&"noite": {&"estofado": Color(0.3, 0.32, 0.55), &"almofada": Color(0.95, 0.78, 0.45), &"madeira": Color(0.55, 0.42, 0.36),
		&"pes": Color(0.3, 0.22, 0.2), &"coberta": Color(0.42, 0.36, 0.7), &"coberta_clara": Color(0.62, 0.58, 0.86),
		&"travesseiro": Color(0.98, 0.9, 0.7), &"colchao": Color(0.92, 0.9, 0.95)},
}


static func palette(id: StringName) -> Dictionary:
	return PALETTES.get(id, PALETTES[&"menta"])


## A random palette for a level (pass the level's own RandomNumberGenerator so a seed repeats it).
static func random_palette(rng: RandomNumberGenerator) -> Dictionary:
	var ids := PALETTES.keys()
	return PALETTES[ids[rng.randi_range(0, ids.size() - 1)]]


## Recolours every piece under `root` by role (its glb material names, ROLES). Works on the prop_pbr_detail
## ShaderMaterials TestRoom._furniture makes (their `tint`) and on plain glb materials (a copy is tinted).
## Glowing parts (lamp shade, bulbs) are never touched.
static func apply_palette(root: Node, pal: Dictionary) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.mesh.get_surface_count() == 0:
			continue
		var src := m.mesh.surface_get_material(0)
		if src == null:
			continue
		var role: Variant = ROLES.get(src.resource_name.get_slice(".", 0))
		if role == null or not pal.has(role):
			continue
		var col: Color = pal[role]
		var ov := m.material_override
		if ov is ShaderMaterial:
			(ov as ShaderMaterial).set_shader_parameter(&"tint", col)
		elif src is BaseMaterial3D and not (src as BaseMaterial3D).emission_enabled:
			var mat := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
			mat.albedo_color = col
			if role == &"coberta" or role == &"coberta_clara":  # the blanket sheen (human): soft fresnel rim, the glTF import drops it
				mat.rim_enabled = true
				mat.rim = 0.5
				mat.rim_tint = 0.5
			m.material_override = mat


## Collision boxes of a modular piece, [[size, centre], ...] in its Godot space (for TestRoom._furniture).
## Beds block only at the legs, the frame (above the robot) and the headboard: the robot drives under them.
static func shapes(id: StringName) -> Array:
	var out: Array = []
	match id:
		&"sofa_1", &"sofa_2", &"sofa_3", &"sofa_l":
			var n := {&"sofa_1": 1, &"sofa_2": 2, &"sofa_3": 3, &"sofa_l": 3}[id] as int
			var l := 0.34 + 0.62 * n + 0.02
			out.append([Vector3(0.65, 0.5, l), Vector3(0.0, 0.25, 0.0)])
			if id == &"sofa_l":  # the chaise, toward +X at the +Blender-Y end (Godot -Z)
				out.append([Vector3(0.62, 0.3, 0.79), Vector3(0.615, 0.15, -0.705)])
		&"cama_solteiro", &"cama_casal":
			var w := 0.8 if id == &"cama_solteiro" else 1.3
			out.append_array(_bed_shapes(w, 1.55, BED_LIFT))
			out.append([Vector3(w, 0.67, 0.07), Vector3(0.0, 0.335, -0.74)])  # headboard
		&"beliche":
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					out.append([Vector3(0.07, 1.16, 0.07), Vector3(sx * 0.365, 0.58, sz * 0.74)])
			out.append([Vector3(0.76, 0.13, 1.47), Vector3(0.0, BED_LIFT + 0.065, -0.02)])
			out.append([Vector3(0.76, 0.13, 1.47), Vector3(0.0, 0.66 + 0.065, -0.02)])
			out.append([Vector3(0.06, 0.9, 0.38), Vector3(0.42, 0.45, 0.445)])     # ladder
	return out


static func _bed_shapes(w: float, l: float, lift: float) -> Array:
	var out: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append([Vector3(0.07, lift, 0.07), Vector3(sx * (w / 2.0 - 0.07), lift / 2.0, sz * (l / 2.0 - 0.08))])
	out.append([Vector3(w, 0.13, l - 0.06), Vector3(0.0, lift + 0.065, 0.03)])  # frame + mattress, above the robot
	return out


## No dead gaps under furniture (human): a piece either stands high enough for the robot to drive under it
## (RAISED: sofas, beds; collision only on the legs and the parts above) or sits on a solid recessed plinth
## (every other piece with little feet: rack, nightstand...). Called deferred by TestRoom._furniture, after
## the level has scaled the model (fase1's FURN_SCALE), so the clearance is in real metres.
const RAISED := [&"sofa", &"sofa_1", &"sofa_2", &"sofa_3", &"sofa_l", &"cama", &"cama_solteiro", &"cama_casal", &"beliche"]
const CLEAR_M := 0.115       ## m under a raised piece: the robot's collider (0.095) plus a little; the polish pad / blades may poke (human: lower the sofa)
const LEG_THICK := 1.8       ## thin legs of raised pieces get this much fatter (human: thin tall legs looked odd)
const PLINTH_INSET := 0.035  ## piece units the plinth sits in from the body's footprint
const FLOOR_EPS := 0.004


static func fit(body: StaticBody3D, id: StringName) -> void:
	if not is_instance_valid(body) or body.get_child_count() == 0:
		return
	var model := body.get_child(0) as Node3D
	var sc := maxf(model.scale.y, 0.01)
	var meshes: Array[MeshInstance3D] = []
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(m)
	var grounded: Array[MeshInstance3D] = []   # parts standing on the floor: feet, legs, headboards, posts
	var lifted: Array[MeshInstance3D] = []
	for m in meshes:
		(grounded if _box(m, model).position.y < FLOOR_EPS else lifted).append(m)
	if lifted.is_empty() or grounded.is_empty():
		return
	var under := INF
	for m in lifted:
		under = minf(under, _box(m, model).position.y)
	if id in RAISED:
		var want := CLEAR_M / sc
		var d := want - under
		if d <= 0.0:
			return
		for m in lifted:
			m.global_position += model.global_basis.y.normalized() * d * sc
		for m in grounded:  # stretched up from the floor so they still reach the lifted parts
			var top := _box(m, model).end.y
			var k := (top + d) / maxf(top, 0.001)
			var to_model := model.global_transform.affine_inverse() * m.global_transform
			var bx := _box(m, model)
			var kx := LEG_THICK if bx.size.x * bx.size.z < 0.02 else 1.0  # legs, not headboards
			var cx := Vector3(bx.get_center().x, 0.0, bx.get_center().z)
			to_model = Transform3D(Basis.IDENTITY, cx) * Transform3D(Basis.from_scale(Vector3(kx, k, kx)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -cx) * to_model
			m.global_transform = model.global_transform * to_model
		# collision: each grounded part, plus one box over everything lifted (above the robot)
		for c in body.get_children():
			if c is CollisionShape3D:
				c.free()
		var top_box := AABB()
		var first := true
		for m in lifted:
			var b := _box(m, model)
			top_box = b if first else top_box.merge(b)
			first = false
		for b: AABB in [top_box] + grounded.map(func(g): return _box(g, model)):
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = b.size * model.scale
			cs.shape = bs
			cs.position = model.transform * b.get_center()
			body.add_child(cs)
		return
	# low piece: its little feet read as a gap the robot cannot enter -> a solid plinth instead
	if under * sc > CLEAR_M * 0.9:  # gaps this tall the robot clears anyway
		return  # tall enough to be a real "under" (tables): leave it
	var foot_mat: MeshInstance3D = null
	for m in grounded:
		if _box(m, model).size.x * _box(m, model).size.z < 0.02:  # only small feet/legs go; big grounded parts stay
			foot_mat = m
			m.visible = false
	if foot_mat == null:
		return
	var foot := AABB()
	var f0 := true
	for m in lifted:
		var b := _box(m, model)
		if b.position.y <= under + 0.02:  # the body resting on the feet sets the footprint
			foot = b if f0 else foot.merge(b)
			f0 = false
	var plinth := MeshInstance3D.new()
	plinth.name = "Plinth"
	var bm := BoxMesh.new()
	bm.size = Vector3(maxf(foot.size.x - PLINTH_INSET * 2.0, 0.02), under + 0.01, maxf(foot.size.z - PLINTH_INSET * 2.0, 0.02))
	bm.material = foot_mat.mesh.surface_get_material(0)  # same role (pes): palettes recolour it
	plinth.mesh = bm
	plinth.material_override = foot_mat.material_override
	plinth.position = Vector3(foot.get_center().x, (under + 0.01) * 0.5, foot.get_center().z)
	model.add_child(plinth)


## A mesh's box in the model's own space (piece units).
static func _box(m: MeshInstance3D, model: Node3D) -> AABB:
	return (model.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
