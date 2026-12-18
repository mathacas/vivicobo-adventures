class_name BlowerFX
extends Node3D
## Soprador VFX (Cortador + SQUARE), human: the Aspirar swirl turned inside out, a soft smoky air swirl
## on the floor (air_swirl.gdshader, shared with SuctionFX; swirl = -1 spirals OUTWARD). What you see
## is what pushes: the swirl's radius is REACH, the radius where GardenLeaves feels the wind, and it
## pulses with the real push: a puff every PERIOD while held, each a fast burst that dies away
## (gust()). The swirl swells out with each burst and settles between them (Disney: anticipation =
## it pulls in a little before the first puff, then the burst overshoots and settles).
##   feed(active, delta) each physics step (Robot).  gust() = blow strength now, falloff(dist) = share
##   of it at a distance (GardenLeaves uses both). The blower does not move dust (human).

const SHADER := preload("res://assets/shaders/air_swirl.gdshader")
const PUFFS := 4
const PERIOD := 0.45   ## s between puffs while held
const LIFE := 0.6      ## s of one puff's push
const REACH := 0.8     ## m from the robot centre: where the wind (and the swirl) stops
const GATHER := 0.09   ## s of anticipation before the first puff
const K := 160.0       ## swirl spring (stiff, a little bouncy)
const C := 12.0

var _ages := [-1.0, -1.0, -1.0, -1.0]
var _next := 0.0
var _on := false
var _k := 0.0
var _kv := 0.0
var _mesh: MeshInstance3D
var _mat: ShaderMaterial


func _ready() -> void:
	top_level = true
	_mat = ShaderMaterial.new()
	_mat.render_priority = 1  # drawn after other see-through floor layers (rug edges, wet sheen)
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"swirl", -1.0)
	_mat.set_shader_parameter(&"inner", Robot.RADIUS * 0.85 / REACH)
	_mat.set_shader_parameter(&"speed", 3.2)  # spins fast (human)
	_mat.set_shader_parameter(&"twist", 1.8)
	_mat.set_shader_parameter(&"tint", Vector3(1.0, 1.0, 1.0))  # white wind (human)
	_mat.set_shader_parameter(&"strength", 0.34)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * REACH * 2.0
	_mesh = MeshInstance3D.new()
	_mesh.mesh = plane
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.visible = false
	add_child(_mesh)


## True while any puff is still out.
func puffing() -> bool:
	for a: float in _ages:
		if a >= 0.0:
			return true
	return false


## True while the swirl is on screen (tests).
func showing() -> bool:
	return _mesh.visible


## How hard the air blows now, 0..1: each puff hits fast (a burst) then dies away; slightly below
## zero during the anticipation gather (a tiny suck-in before the first puff).
func gust() -> float:
	var g := 0.0
	for a: float in _ages:
		if a >= 0.0:
			g = maxf(g, a / 0.06 if a < 0.06 else exp(-(a - 0.06) * 4.5))
	if g == 0.0 and _on and _next < GATHER:
		return -0.25 * clampf(1.0 - _next / GATHER, 0.0, 1.0)
	return g


## Share of the gust felt at `dist` m from the robot centre: full at the body, none at REACH.
static func falloff(dist: float) -> float:
	return pow(1.0 - clampf((dist - Robot.RADIUS) / (REACH - Robot.RADIUS), 0.0, 1.0), 1.3)


func feed(active: bool, delta: float) -> void:
	if active and not _on:
		_next = GATHER
		_kv = -2.0  # anticipation: it draws in a little before the first puff
	_on = active
	if active:
		_next -= delta
		if _next <= 0.0:
			_next += PERIOD
			for i in PUFFS:
				if _ages[i] < 0.0:
					_ages[i] = 0.0
					break
	for i in PUFFS:
		if _ages[i] >= 0.0:
			_ages[i] += delta
			if _ages[i] > LIFE:
				_ages[i] = -1.0
	# the swirl follows the real push: a calm base while held, swelling with each burst
	var g := maxf(gust(), 0.0)
	var want := (0.45 + 0.75 * g) if active else 0.0
	_kv += (K * (want - _k) - C * _kv) * delta
	_k = clampf(_k + _kv * delta, -0.2, 1.4)
	var vis := absf(_k) > 0.01 or active
	_mesh.visible = vis
	if not vis:
		return
	var parent := get_parent() as Node3D
	if parent:
		var lift := 0.008
		var gl := 0.0
		# over the lawn it stays ON the ground (human: "it must not rise") and is pulled nearer only in depth, so
		# the blades never cover it
		for p: FloorPatch in get_tree().get_nodes_in_group(FloorPatch.GROUP):
			if p.grass and p.contains(parent.global_position, REACH):
				gl = maxf(gl, 0.05 + p.grass_height(parent.global_position) * 0.16)
		# a rug within reach: lie on top of it (it would hide the swirl); TODO: the shared rug surface
		# helper when it lands (docs/arquitetura.md)
		if Rug.at(get_tree(), parent.global_position, REACH):
			lift = maxf(lift, Rug.RUG_H + 0.012)
		_mesh.global_position = parent.global_position + Vector3(0, lift, 0)
		_mat.set_shader_parameter(&"depth_lift", gl)
	# it spreads out with each burst (grows a little past its rest size, then settles)
	var s := lerpf(0.8, 1.0, clampf(_k, 0.0, 1.0)) + 0.05 * maxf(_k - 1.0, 0.0)
	_mesh.scale = Vector3(s, 1.0, s)
	_mat.set_shader_parameter(&"fade", clampf(_k, 0.0, 1.3))
