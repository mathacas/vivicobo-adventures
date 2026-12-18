class_name RobotFlag
extends Node3D
## The cloth of an antenna flag (antena_bandeira_<id>.glb, mesh FlagCloth under Tip): paints it
## (assets/shaders/robot_flag.gdshader, design per id), turns it about the pole to stream away from the travel
## (eased, so it swings round on turns) and feeds the speed to the wave. RobotModel adds one per worn flag.

const SHADER := preload("res://assets/shaders/robot_flag.gdshader")
const DESIGNS := {&"brasil": 0, &"japao": 1, &"portugal": 2, &"italia": 3, &"franca": 4, &"alemanha": 5,
	&"argentina": 6, &"corrida": 7, &"vermelha": 8, &"azul": 9, &"amarela": 10, &"arco_iris": 11}
const FULL_SPEED := 0.9    ## m/s at which it fully streams
const TURN_RATE := 7.0     ## how fast it swings round to stream behind
const POLE_THICK := 1.8    ## the pole pieces, thicker (human: too thin)

var mat: ShaderMaterial
var _cloth: MeshInstance3D
var _yaw := 0.0
var _wdir := Vector3.ZERO  ## world direction of the free end (see _physics_process)
var _hvs := Vector3.ZERO  ## smoothed robot velocity: tiny taps must not swing the flag round
var _wind := 0.0
var _p := Vector3.ZERO
var _started := false


## `design` = the id after "bandeira_" (DESIGNS). False when the glb has no FlagCloth.
func setup(inst: Node3D, design: StringName) -> bool:
	name = "RobotFlag"
	_cloth = inst.find_child("FlagCloth*", true, false) as MeshInstance3D
	if _cloth == null:
		return false
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"design", DESIGNS.get(design, 8))
	_cloth.material_override = mat
	for pole in inst.find_children("Pole*", "MeshInstance3D", true, false):
		if not String(pole.name).begins_with("PoleFinial"):
			(pole as Node3D).scale = Vector3(POLE_THICK, 1.0, POLE_THICK)
	return true


## CLOTH PHYSICS (human: "it looks like a plane waved by a shader... just turn on physics and let it float
## naturally as we drive, like the scarf"). A small verlet cloth in world space: the pole edge is pinned to
## the glb's FlagCloth (it follows the antenna's spring), every other point has gravity, air drag toward the
## RELATIVE wind (= minus the robot's travel) and the grid's distance constraints. Still, it hangs; driving,
## it streams behind and ripples by itself. Drawn on a mesh rebuilt each tick; the shader only paints it.
const NX := 9          ## points along (pole -> fly end)
const NY := 6          ## points down
const GRAV := 2.2      ## m/s², softened: a tiny flag in a toy world (streams near level at a run)
const DRAG := 14.0     ## pull toward the air's speed, 1/s (streams near level at a run)
const DAMP := 0.985    ## per substep
const ITER := 6        ## constraint passes per substep
const SUBSTEPS := 2
const FLUTTER := 0.35  ## sideways gusts, share of the wind speed

var _pts := PackedVector3Array()
var _old := PackedVector3Array()
var _rest := PackedVector3Array()   # local (FlagCloth frame) positions of the grid
var _uv := PackedVector2Array()
var _cons: Array[Vector3i] = []     # (a, b, rest length * 1000 as int is lossy: see _len)
var _len := PackedFloat32Array()
var _mesh: ImmediateMesh
var _draw: MeshInstance3D
var _t := 0.0


func _build_cloth() -> void:
	var b: AABB = _cloth.get_aabb()
	var x0 := b.position.x
	var x1 := b.end.x
	var y1 := b.end.y        # top
	var y0 := b.position.y   # bottom
	_rest.clear()
	_uv.clear()
	for j in NY:
		for i in NX:
			var u := float(i) / (NX - 1)
			var v := float(j) / (NY - 1)
			_rest.append(Vector3(lerpf(x0, x1, u), lerpf(y1, y0, v), 0.0))
			_uv.append(Vector2(u, v))
	var xf := _cloth.global_transform
	_pts.resize(_rest.size())
	_old.resize(_rest.size())
	for k in _rest.size():
		_pts[k] = xf * _rest[k]
		_old[k] = _pts[k]
	_cons.clear()
	_len.clear()
	for j in NY:
		for i in NX:
			var k := j * NX + i
			if i < NX - 1: _con(k, k + 1)
			if j < NY - 1: _con(k, k + NX)
			if i < NX - 1 and j < NY - 1:
				_con(k, k + NX + 1)
				_con(k + 1, k + NX)
			if i < NX - 2: _con(k, k + 2)  # bend: it ripples, it does not crumple
	_mesh = ImmediateMesh.new()
	_draw = MeshInstance3D.new()
	_draw.name = "FlagClothSim"
	_draw.mesh = _mesh
	_draw.material_override = mat
	_draw.top_level = true  # world-space vertices
	_draw.cast_shadow = _cloth.cast_shadow
	_draw.layers = _cloth.layers
	_cloth.add_sibling(_draw)
	_draw.global_transform = Transform3D.IDENTITY
	_cloth.visible = false
	mat.set_shader_parameter(&"simulated", true)


func _con(a: int, b: int) -> void:
	_cons.append(Vector3i(a, b, 0))
	_len.append(_rest[a].distance_to(_rest[b]))  # local: times the live scale in the tick (the model scales after setup)


## Physics tick, not _process: with physics interpolation on, global positions only change on physics ticks.
func _physics_process(delta: float) -> void:
	if _cloth == null or delta <= 0.0 or not _cloth.is_inside_tree():
		return
	if _mesh == null:
		_build_cloth()
	var body := _body()
	var p := body.global_position if body else global_position
	if not _started or (p - _p).length() > 0.5:
		_p = p
		_started = true
		for k in _pts.size():  # teleport: rebuild in place
			_pts[k] = _cloth.global_transform * _rest[k]
			_old[k] = _pts[k]
	var v := (p - _p) / delta
	_p = p
	_hvs = _hvs.lerp(Vector3(v.x, 0.0, v.z), 1.0 - exp(-10.0 * delta))
	var air := -_hvs  # relative wind (for the gusts); the world air itself is still
	var spd := air.length()
	var side := air.cross(Vector3.UP).normalized() if spd > 0.01 else Vector3.ZERO
	var h := delta / SUBSTEPS
	var xf := _cloth.global_transform
	var sc := xf.basis.get_scale().x
	for s in SUBSTEPS:
		_t += h
		for k in _pts.size():
			if k % NX == 0:  # pole edge: pinned
				_pts[k] = xf * _rest[k]
				_old[k] = _pts[k]
				continue
			var cur := _pts[k]
			var vel := (cur - _old[k]) / h
			var u := float(k % NX) / (NX - 1)
			# a gust that travels down the cloth, stronger at the fly end and with the speed
			var gust := side * spd * FLUTTER * sin(_t * 17.0 - u * 6.0 + float(k / NX) * 0.9) * u
			var acc := Vector3.DOWN * GRAV + (gust - vel) * DRAG
			_old[k] = cur
			_pts[k] = cur + vel * h * DAMP + acc * h * h
		for it in ITER:
			for c in _cons.size():
				var a := _cons[c].x
				var b2 := _cons[c].y
				var d := _pts[b2] - _pts[a]
				var dl := d.length()
				if dl < 1e-6:
					continue
				var diff := (dl - _len[c] * sc) / dl
				var pa := a % NX == 0
				var pb := b2 % NX == 0
				if pa and pb:
					continue
				if pa:
					_pts[b2] -= d * diff
				elif pb:
					_pts[a] += d * diff
				else:
					_pts[a] += d * diff * 0.5
					_pts[b2] -= d * diff * 0.5
	_redraw()


func _redraw() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in NY - 1:
		for i in NX - 1:
			var k := j * NX + i
			for q: int in [k, k + NX, k + 1, k + 1, k + NX, k + NX + 1]:
				_mesh.surface_set_normal(_normal(q))
				_mesh.surface_set_uv(_uv[q])
				_mesh.surface_add_vertex(_pts[q])
	_mesh.surface_end()


func _normal(k: int) -> Vector3:
	var i := k % NX
	var j := k / NX
	var dx := _pts[j * NX + mini(i + 1, NX - 1)] - _pts[j * NX + maxi(i - 1, 0)]
	var dy := _pts[mini(j + 1, NY - 1) * NX + i] - _pts[maxi(j - 1, 0) * NX + i]
	var n := dy.cross(dx)
	return n.normalized() if n.length() > 1e-9 else Vector3.FORWARD


func _body() -> Node3D:
	var n := get_parent()
	while n and not (n is RobotModel):
		n = n.get_parent()
	return n as Node3D
