class_name BalloonStrings
extends Node3D
## The balloons hat (chapeu_baloes.glb: Balloon1..3 bodies, String1..3 unit-long strings from the clip):
## each balloon is a buoyant verlet point on a string from the clip, in WORLD space, so they lag, swing on
## turns, bob on hops and bump each other. The strings are re-aimed and stretched every frame.
## RobotModel adds one when the balloons are worn.

@export var lift := 2.2         ## m/s^2 of buoyancy: helium, they always float back up over the robot
@export var damping := 2.6      ## per second (air drag): calm, they follow turns smoothly instead of whipping
@export var push := 6.0         ## balloons keep apart (m/s^2 when touching)
@export var size := 2.4         ## balloon body scale (grows up from the knot; the strings keep their length)
@export var string_mult := 1.9  ## strings longer than in the glb: the big balloons float clear above the robot
@export var segs := 7           ## string pieces: a slack string bows (a sagging curve) instead of a straight rod

var _inst: Node3D
var _balloons: Array[Node3D] = []
var _strings: Array[Node3D] = []
var _pieces: Array = []           ## per string: segs Node3D copies of the unit String mesh
var _rest: Array[Vector3] = []     ## rest offset from the clip, local units
var _p: Array[Vector3] = []        ## world positions
var _prev: Array[Vector3] = []
var _anchor_local := Vector3(0, 0.006, 0)
var _started := false
var _t := 0.0
@export var hover := 0.8    ## floats at this fraction of the string length above the clip: the string stays a little slack
@export var bob := 0.05     ## gentle up/down drift while hovering (x the string length)


func setup(inst: Node3D) -> bool:
	name = "BalloonStrings"
	_inst = inst
	for k in 3:
		var b := inst.find_child("Balloon%d" % (k + 1), true, false) as Node3D
		var s := inst.find_child("String%d" % (k + 1), true, false) as Node3D
		if b == null or s == null:
			return false
		_balloons.append(b)
		_strings.append(s)
		var ps: Array[Node3D] = [s]
		for i in segs - 1:
			var c := s.duplicate() as Node3D
			s.get_parent().add_child(c)
			ps.append(c)
		_pieces.append(ps)
		_make_translucent(b)
	return true


func _anchor_world() -> Vector3:
	return _inst.global_transform * _anchor_local


func _start() -> void:
	_rest.clear()
	_p.clear()
	_prev.clear()
	for b in _balloons:
		var local := _inst.global_transform.affine_inverse() * b.global_position
		_rest.append((local - _anchor_local) * string_mult)
		_p.append(b.global_position)
		_prev.append(b.global_position)
	_started = true


## Physics tick, not _process: with physics interpolation on, global positions only change on physics ticks,
## so per-frame reads at a higher render rate saw stalls and jumps (velocity spikes: the jitter the human saw).
func _physics_process(delta: float) -> void:
	if _inst == null or delta <= 0.0 or not _inst.is_inside_tree():
		return
	if not _started:
		_start()
	var a := _anchor_world()
	var to_world := _inst.global_basis
	var scl := to_world.get_scale().x
	if (_p[0] - a).length() > 2.0:  # teleport
		_start()
	var dt := minf(delta, 1.0 / 30.0)
	_t += dt
	var r := 0.0175 * scl * 1.05 * lerpf(1.0, size, 0.7)  # bigger balloons spread a little (they fan out above the knots)
	for k in _p.size():
		var p := _p[k]
		var v := (p - _prev[k]) * (1.0 - clampf(damping * dt, 0.0, 0.5))
		# neutral buoyancy: a soft spring to a hover height a bit under the full string (slack, bowed string),
		# drifting up and down a little, each balloon on its own phase
		var ln := (_rest[k] * scl).length()
		var want_y := a.y + ln * (hover + bob * sin(_t * 1.1 + float(k) * 2.1))
		var acc := Vector3.UP * clampf((want_y - p.y) * lift * 2.5, -lift, lift * 1.5)
		# a soft pull toward its own spot in the bunch (so they spread instead of merging)
		var home := a + to_world * _rest[k]
		var h := home - p
		acc += Vector3(h.x, 0.0, h.z) * 2.0
		for j in _p.size():
			if j != k:
				var d := p - _p[j]
				var l := d.length()
				if l < 2.0 * r and l > 1e-5:
					acc += d / l * push * (2.0 * r - l) / r
		_prev[k] = p
		p += v + acc * dt * dt
		# the string: never longer than its rest length
		var length := (_rest[k] * scl).length()
		var off := p - a
		var min_up := length * 0.55   # helium: never dips down through the robot
		if off.y < min_up:
			p.y = a.y + min_up
			off = p - a
		if off.length() > length:
			p = a + off.normalized() * length
		_p[k] = p
	var inv := _inst.global_transform.affine_inverse()
	var a_local := _anchor_local
	for k in _p.size():
		var bl := inv * _p[k]
		var dir := bl - a_local
		var len := dir.length()
		if len < 1e-5:
			continue
		var y := dir / len
		var basis := _aim(y)
		_balloons[k].transform = Transform3D(basis.scaled_local(Vector3(size, size * 0.86, size)), bl)  # 0.86: the glb body is 1.18 tall, this reads round
		_lay_string(k, a_local, bl, (_rest[k]).length())


## A basis whose +Y is `y` (no roll).
static func _aim(y: Vector3) -> Basis:
	var x := Vector3.FORWARD.cross(y)
	if x.length() < 1e-4:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


## String k from the clip `a` to the knot `b` (local units). Taut = straight; slack (shorter than `rest`)
## = a quadratic bow sagging down (and a little away from the bunch), so a tugged balloon drifting back up
## shows a loose, curvy string.
func _lay_string(k: int, a: Vector3, b: Vector3, rest: float) -> void:
	var d := (b - a).length()
	var slack := maxf(rest - d, 0.0)
	var sag := sqrt(3.0 * d * slack / 8.0) if d > 1e-5 else 0.0   # parabola arc ~ d + 8h^2/(3d)
	var down := (_inst.global_transform.affine_inverse().basis * Vector3.DOWN).normalized()
	var side := (b - a).cross(down)
	var bow := (down + side.normalized() * 0.3 * (1.0 if k % 2 == 0 else -1.0)).normalized() if side.length() > 1e-6 else down
	var ctrl := (a + b) * 0.5 + bow * sag * 2.0
	var ps: Array = _pieces[k]
	var n := ps.size()
	var prev := a
	for i in n:
		var t := float(i + 1) / n
		var q := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		var dir := q - prev
		var l := dir.length()
		if l > 1e-6:
			(ps[i] as Node3D).transform = Transform3D(_aim(dir / l).scaled_local(Vector3(1.0, l, 1.0)), prev)
		prev = q


## The balloon's rubber: subsurface + backlight (the light glows through it) and a glossy skin.
static func _make_translucent(b: Node3D) -> void:
	for m: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		var src := m.mesh.surface_get_material(0) as BaseMaterial3D
		if src == null:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = src.albedo_color
		mat.roughness = 0.28
		mat.metallic_specular = 0.6
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.5
		mat.clearcoat_roughness = 0.15
		mat.subsurf_scatter_enabled = true
		mat.subsurf_scatter_strength = 0.6
		mat.subsurf_scatter_skin_mode = false
		mat.backlight_enabled = true
		mat.backlight = src.albedo_color.lightened(0.2) * 0.75
		mat.rim_enabled = true
		mat.rim = 0.25
		mat.rim_tint = 0.8
		m.material_override = mat
