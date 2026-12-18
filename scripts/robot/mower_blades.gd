class_name MowerBlades
extends Node3D
## Mower blades (Cortador, Robot.mowing): three steel blades spinning under the robot; only their tips
## poke out past the body edge (to Robot.mow_reach()), so the robot reads as a mower while it cuts.
## "lâmina plus" (items.lamina_plus) adds a second, longer ring of three, offset between the first.
## Child of the robot, on the floor (not on the visual pivot).
## Animation (Disney): pops out on an under-damped spring (anticipation: a small pull in first, then
## overshoot past the reach and settle), spins up eased and coasts down after release (follow-through),
## then tucks back under the body.
##   tick(on, reach, plus, delta) each physics step.

const Y := 0.016               ## m above the floor: under the black bumper once the body rides up (LIFT)
const LIFT := 0.028            ## m the body rides up on the blades while they are out (like the polish pad)
const TIP_OUT := 0.04          ## m the tips show past the cut reach (human: further out, visible under the bumper)
const ROOT := 0.03             ## m: blades start at the hub
const K := 260.0
const C := 14.0                ## < 2 sqrt(K): one soft overshoot
const SPIN := 22.0             ## rad/s while cutting
const ANTICIPATE := 0.08       ## s of pull-in before the pop

var ext := 0.0                 ## 0 tucked .. 1 out to the reach (overshoots a little)
var _ext_v := 0.0
var _on := false
var _pull := 0.0               ## anticipation timer
var _spin_w := 0.0
var _rings: Array[Node3D] = []  ## [base ring, lâmina plus ring]
var _plus := 0.0               ## 0..1 eased: the second ring grows in
var _plus_v := 0.0


func _ready() -> void:
	name = "MowerBlades"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.84, 0.88)
	mat.metallic = 0.85
	mat.roughness = 0.28
	mat.emission_enabled = true  # steel still glints in the body's shadow and over dark grass
	mat.emission = Color(0.22, 0.23, 0.25)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for ring in 2:
		var holder := Node3D.new()
		holder.position.y = Y + ring * 0.004  # the plus ring rides just over the base one
		holder.rotation.y = ring * TAU / 6.0
		for b in 3:
			var m := MeshInstance3D.new()
			m.mesh = _blade_mesh()
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.rotation.y = b * TAU / 3.0
			holder.add_child(m)
		holder.visible = false
		add_child(holder)
		_rings.append(holder)


## One blade along +X from the hub to 1 (scaled to the reach): wide at the root, a thin tip swept back
## against the turn, a slight upward tilt at the tip so it catches the light.
static func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(0.0, 0.0, -0.09), Vector3(0.0, 0.0, 0.08), Vector3(0.94, 0.012, 0.035), Vector3(1.0, 0.016, -0.01), Vector3(0.9, 0.01, -0.06)]
	st.set_normal(Vector3.UP)
	for tri: Array in [[0, 1, 2], [0, 2, 4], [4, 2, 3]]:
		for k: int in tri:
			st.add_vertex(pts[k])
	return st.commit()


func tick(on: bool, reach: float, plus: bool, delta: float) -> void:
	if on and not _on:
		_pull = ANTICIPATE
	_on = on
	var target := 0.0
	if _on:
		_pull -= delta
		target = -0.12 if _pull > 0.0 else 1.0  # anticipation: tuck in a touch, then pop
	_ext_v += (K * (target - ext) - C * _ext_v) * delta
	ext = clampf(ext + _ext_v * delta, -0.2, 1.3)
	var pt := 1.0 if (plus and _on) else 0.0
	_plus_v += (K * (pt - _plus) - C * _plus_v) * delta
	_plus = clampf(_plus + _plus_v * delta, -0.2, 1.3)
	var w_want := SPIN if _on else 0.0
	_spin_w = lerpf(_spin_w, w_want, 1.0 - exp(-(5.0 if w_want > _spin_w else 1.6) * delta))
	rotation.y = fposmod(rotation.y + _spin_w * delta, TAU)
	# tucked = the tips just under the body edge; out = to the reach (the base ring stops at the base
	# reach when the plus ring is on: the plus ring is the long one)
	var base_reach := minf(reach, Robot.RADIUS * 1.15) + TIP_OUT
	var tucked := Robot.RADIUS * 0.8
	var lens := [lerpf(tucked, base_reach, ext), lerpf(tucked, reach + TIP_OUT, ext * clampf(_plus, -0.2, 1.3))]
	var shown := [ext > 0.01, _plus > 0.01 and ext > 0.01]  # tucked under the body = hidden
	for i in 2:
		var h := _rings[i]
		h.visible = shown[i]
		var l: float = lens[i]
		h.scale = Vector3(maxf(l, 0.001), 1.0, maxf(l, 0.001))  # uniform in XZ: the 120° blades never shear


## How high the body rides on the spinning blades (m): it rises as they pop out, so they show
## beneath the bumper (Robot adds it like RobotPolishSkirt.lift()).
func lift() -> float:
	return LIFT * clampf(ext, 0.0, 1.0)
