class_name TireStack
extends StaticBody3D
## A stack of car tyres lying flat (garage prop, human 18/12). Procedural: a rubber torus with tread
## bumps and a grey rim disc per tyre, one cylinder collider for the stack. Group xray (hiding behind it
## opens the see-through hole). Sizes are toy scale: the stack is ~0.5 m wide, a tyre ~0.13 m tall.
##   var t := TireStack.new(); t.count = 3; t.position = ...; add_child(t)

@export var count := 2
@export var radius := 0.25       ## outer radius (m)
@export var tire_h := 0.13       ## one tyre's height (m)
@export var lean := 4.0          ## degrees of random wobble per tyre, so the stack looks hand-piled

const RUBBER := Color(0.12, 0.12, 0.13)
const RIM := Color(0.68, 0.7, 0.74)


func _ready() -> void:
	name = "TireStack" if name.begins_with("@") else name
	add_to_group(&"xray")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = tire_h * count
	shape.shape = cyl
	shape.position.y = cyl.height * 0.5
	add_child(shape)
	for i in count:
		var t := Node3D.new()
		t.position = Vector3(rng.randf_range(-0.015, 0.015), tire_h * (i + 0.5), rng.randf_range(-0.015, 0.015))
		t.rotation = Vector3(deg_to_rad(rng.randf_range(-lean, lean)) * 0.3, rng.randf() * TAU, deg_to_rad(rng.randf_range(-lean, lean)) * 0.3)
		add_child(t)
		_tyre(t)


func _tyre(parent: Node3D) -> void:
	var tor := TorusMesh.new()
	var tube := tire_h * 0.5
	tor.outer_radius = radius
	tor.inner_radius = radius - tube * 2.0
	tor.rings = 32
	tor.ring_segments = 12
	var m := MeshInstance3D.new()
	m.mesh = tor
	m.scale = Vector3(1.0, 1.0, 1.0)
	m.material_override = _mat(RUBBER, 0.85)
	parent.add_child(m)
	# tread: small blocks round the outside
	var n := 18
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, tire_h * 0.7, 0.03)
	mm.mesh = bm
	mm.instance_count = n
	for i in n:
		var a := TAU * i / n
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * (radius - 0.004)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m.material_override
	parent.add_child(mi)
	# the rim seen through the hole
	var rim := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = tor.inner_radius + 0.01
	cm.bottom_radius = cm.top_radius
	cm.height = tire_h * 0.4
	rim.mesh = cm
	rim.material_override = _mat(RIM, 0.35)
	parent.add_child(rim)


func _mat(c: Color, rough: float) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = preload("res://assets/shaders/prop_pbr_detail.gdshader")
	s.set_shader_parameter(&"tint", c)
	s.set_shader_parameter(&"use_detail", false)
	s.set_shader_parameter(&"roughness", rough)
	s.set_shader_parameter(&"specular", 0.2)
	return s
