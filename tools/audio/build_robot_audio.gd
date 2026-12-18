extends SceneTree
## Builds the robot's sound set into res://assets/audio/sfx/robot/ (44.1 kHz mono 16-bit).
## Loops are taken from Sonniss GDC 2024 recordings (raw files stay OUT of the repo: pass the folder
## they were unzipped to) or synthesised here (own work). Loops get an equal-power crossfade seam and
## a `smpl` chunk, so Godot's import ("Detect from WAV") loops them.
##
##   godot --headless -s res://tools/audio/build_robot_audio.gd -- src=<abs folder> [analyze]
##
## Sources expected in src (Sonniss GDC 2024 bundle):
##   OBJMisc_HairDryerOnOff04_InMotionAudio_BrokenHairDryer.wav            (bundle 1)
##   WATRMvmt_Soft Movement 01_JSE_WIM.wav                                  (bundle 2)
##   WATRFizz_Fizzing Effervescent Tablets 03_JSE_WIM_Mono.wav              (bundle 2)
##   MACHAppl_Water Cooler, Fridge, Electrical Appliance,_Jake Fielding_Fridge Hums_02.wav (bundle 2)

const RATE := 44100
const OUT := "res://assets/audio/sfx/robot/"
const PEAK_DB := -1.0

const SRC := {
	motor = "OBJMisc_HairDryerOnOff04_InMotionAudio_BrokenHairDryer.wav",
	mop = "WATRMvmt_Soft Movement 01_JSE_WIM.wav",
	fizz = "WATRFizz_Fizzing Effervescent Tablets 03_JSE_WIM_Mono.wav",
	fridge = "MACHAppl_Water Cooler, Fridge, Electrical Appliance,_Jake Fielding_Fridge Hums_02.wav",
}

var _rng := RandomNumberGenerator.new()
var _src := ""


func _init() -> void:
	_rng.seed = 7071
	var analyze := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("src="):
			_src = a.substr(4)
		elif a == "analyze":
			analyze = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if _src != "":
		for k: String in SRC:
			if analyze:
				_analyze(k)
		if not analyze:
			_build_loops()
	if not analyze:
		_build_synth()
	quit()


# ---------------------------------------------------------------- recorded loops

func _analyze(key: String) -> void:
	var w := _open(key)
	if w.is_empty():
		return
	var dur: float = w.frames / float(w.rate)
	var x := _read(w, 0.0, minf(dur, 90.0))
	var line := "%s %.1fs rate %d ch %d bits %d | rms/0.5s dB:" % [key, dur, w.rate, w.ch, w.bits]
	var hop := RATE / 2
	var i := 0
	while i + hop <= x.size():
		line += " %d" % int(linear_to_db(_rms(x.slice(i, i + hop))))
		i += hop
	print(line)


## The steadiest stretch of `len_s` among the loud ones (low RMS spread per 0.1 s block).
func _steady(x: PackedFloat32Array, len_s: float) -> int:
	var blk := RATE / 10
	var nb := x.size() / blk
	var r := PackedFloat32Array()
	for b in nb:
		r.append(_rms(x.slice(b * blk, (b + 1) * blk)))
	var top := 0.0
	for v in r:
		top = maxf(top, v)
	var need := int(len_s * 10.0) + 1
	var best := 0
	var best_s := INF
	for s in nb - need:
		var lo := INF
		var hi := 0.0
		for b in range(s, s + need):
			lo = minf(lo, r[b])
			hi = maxf(hi, r[b])
		if lo < top * 0.45:
			continue
		var spread := hi / maxf(lo, 1e-9)
		if spread < best_s:
			best_s = spread
			best = s
	return best * blk


func _loop_from(key: String, t0: float, scan_s: float, len_s: float, lp_hz: float, hp_hz: float, rms_db: float, out: String) -> void:
	var w := _open(key)
	if w.is_empty():
		return
	var x := _read(w, t0, scan_s)
	var xf := int(0.35 * RATE)
	var at := _steady(x, len_s + 0.4)
	var seg := x.slice(at, at + int(len_s * RATE) + xf)
	if hp_hz > 0.0:
		seg = _hp(seg, hp_hz)
	if lp_hz > 0.0:
		seg = _lp(seg, lp_hz)
	var y := _loopify(seg, xf)
	print("%s: from %.2f s (+%.2f)" % [out, t0 + at / float(RATE), len_s])
	_write(OUT + out, _level(y, rms_db), true)


func _build_loops() -> void:
	# vacuum motor: the hair dryer's running whir, mellowed (pitch/volume follow speed in game)
	_loop_from("motor", 0.0, 40.0, 2.0, 6500.0, 90.0, -20.0, "motor_loop.wav")
	# mop: soft water movements are separate gestures: sliced into one-shot swishes
	_slices("mop", 4, 1.4, 5000.0, 120.0, -24.0, "mop_swish_%02d.wav")
	# (refill_loop.wav is synthesised now: _pour(); the fizz loop was too noisy for the human)
	# waxer: appliance hum
	_loop_from("fridge", 5.0, 50.0, 3.0, 3000.0, 50.0, -22.0, "waxer_hum_loop.wav")


func _loopify(x: PackedFloat32Array, xf: int) -> PackedFloat32Array:
	var n := x.size() - xf
	var y := x.slice(0, n)
	for k in xf:
		var t := float(k) / xf
		y[k] = x[k] * sin(t * PI * 0.5) + x[n + k] * cos(t * PI * 0.5)
	return y


func _open(key: String) -> Dictionary:
	var path: String = _src.path_join(SRC[key])
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("missing source " + path)
		return {}
	var w := {path = path}
	f.seek(12)
	while f.get_position() + 8 <= f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var sz := f.get_32()
		var d := f.get_position()
		if id == "fmt ":
			w.fmt = f.get_16()
			w.ch = f.get_16()
			w.rate = f.get_32()
			f.get_32()
			f.get_16()
			w.bits = f.get_16()
		elif id == "data":
			w.data = d
			w.frames = sz / (w.ch * w.bits / 8)
			return w
		f.seek(d + sz + (sz & 1))
	push_error("no data chunk in " + path)
	return {}


## Mono mixdown of [t0, t0 + dur), resampled to RATE (linear).
func _read(w: Dictionary, t0: float, dur: float) -> PackedFloat32Array:
	var bps: int = w.bits / 8
	var fsz: int = bps * w.ch
	var a := clampi(int(t0 * w.rate), 0, w.frames)
	var b := clampi(int((t0 + dur) * w.rate), a, w.frames)
	var f := FileAccess.open(w.path, FileAccess.READ)
	f.seek(w.data + a * fsz)
	var raw := f.get_buffer((b - a) * fsz)
	var n := raw.size() / fsz
	var mono := PackedFloat32Array()
	mono.resize(n)
	var float_fmt: bool = w.fmt == 3
	var ch: int = w.ch
	var src_rate: int = w.rate
	for i in n:
		var acc := 0.0
		for c in ch:
			var o: int = i * fsz + c * bps
			if float_fmt:
				acc += raw.decode_float(o)
			elif bps == 2:
				acc += raw.decode_s16(o) / 32768.0
			elif bps == 3:
				var v := raw[o] | (raw[o + 1] << 8) | (raw[o + 2] << 16)
				if v & 0x800000:
					v -= 0x1000000
				acc += v / 8388608.0
			else:
				acc += raw.decode_s32(o) / 2147483648.0
		mono[i] = acc / ch
	if w.rate == RATE:
		return mono
	# anti-alias before decimating
	var lo := _lp(_lp(mono, RATE * 0.45, src_rate), RATE * 0.45, src_rate)
	var step: float = src_rate / float(RATE)
	var m := int((n - 1) / step)
	var out := PackedFloat32Array()
	out.resize(m)
	for i in m:
		var p := i * step
		var k := int(p)
		out[i] = lerpf(lo[k], lo[mini(k + 1, n - 1)], p - k)
	return out


# ---------------------------------------------------------------- synthesised (own work)

func _build_synth() -> void:
	for i in 4:
		_one_shot("bubble_pop_%02d.wav" % (i + 1), _bubble(_rng.randf_range(900.0, 1700.0)), -30.0)
	for i in 3:
		_one_shot("paint_stick_%02d.wav" % (i + 1), _sticky(), -28.0)
	_one_shot("sonar_ping.wav", _ping(), -24.0)
	_write(OUT + "refill_loop.wav", _level(_pour(), -26.0), true)
	_write(OUT + "mower_loop.wav", _level(_mower(), -24.0), true)
	for i in 5:
		_one_shot("grass_snip_%02d.wav" % (i + 1), _snip(), -30.0)
	for i in 6:
		_one_shot("vacuum_grit_%02d.wav" % (i + 1), _grit(), -32.0)
	for i in 4:
		_one_shot("vacuum_grit_low_%02d.wav" % (i + 1), _grit_low(), -32.0)
	for i in 4:
		_one_shot("rag_squeak_%02d.wav" % (i + 1), _squeak(i % 2 == 1), -30.0)
	for i in 3:
		_one_shot("hop_boing_%02d.wav" % (i + 1), _boing(), -24.0)
	for i in 3:
		_one_shot("hop_land_%02d.wav" % (i + 1), _land(), -26.0)
	_one_shot("tank_empty.wav", _empty(), -27.0)


## A soap bubble: a tiny click and a short rising sine (Minnaert-like chirp).
func _bubble(f0: float) -> PackedFloat32Array:
	var n := int(0.07 * RATE)
	var y := _zeros(n)
	var ph := 0.0
	for k in n:
		var t := float(k) / RATE
		var f := f0 * (1.0 + 2.2 * t / 0.07)
		ph += TAU * f / RATE
		y[k] = sin(ph) * exp(-t / 0.014) * (1.0 - exp(-t / 0.0006))
	var click := _zeros(n)
	for k in int(0.002 * RATE):
		click[k] = _rng.randf_range(-1.0, 1.0) * (1.0 - k / (0.002 * RATE))
	_mix(y, _hp(click, 2000.0), 0.25)
	return y


## Paint on the wheels: a soft tacky peel (low-passed noise crackle) with a wet low squelch.
func _sticky() -> PackedFloat32Array:
	var dur := _rng.randf_range(0.11, 0.16)
	var n := int(dur * RATE)
	var y := _zeros(n)
	# peel: a burst of tiny ticks, denser in the middle
	for k in n:
		var t := float(k) / n
		var dens := sin(t * PI) * 0.06
		if _rng.randf() < dens:
			y[k] = _rng.randf_range(-1.0, 1.0)
	y = _lp(_hp(y, 700.0), 4200.0)
	# squelch: a falling low tone
	var ph := 0.0
	var f0 := _rng.randf_range(260.0, 340.0)
	for k in n:
		var t := float(k) / RATE
		ph += TAU * f0 * (1.0 - 0.45 * t / dur) / RATE
		y[k] += 0.5 * sin(ph + 0.6 * sin(ph * 0.5)) * sin(PI * float(k) / n) ** 1.5
	return y


## Sonar: a round, glassy ping with a soft echo (two partials, a slight downward glide).
func _ping() -> PackedFloat32Array:
	var n := int(1.4 * RATE)
	var y := _zeros(n)
	for e: Array in [[0.0, 1.0], [0.28, 0.32], [0.56, 0.11]]:
		var at := int(e[0] * RATE)
		var ph := 0.0
		var ph2 := 0.0
		for k in n - at:
			var t := float(k) / RATE
			var f := 1320.0 * (1.0 - 0.03 * (1.0 - exp(-t / 0.15)))
			ph += TAU * f / RATE
			ph2 += TAU * f * 2.01 / RATE
			var env := (1.0 - exp(-t / 0.004)) * exp(-t / 0.22)
			y[at + k] += e[1] * env * (sin(ph) + 0.18 * sin(ph2) * exp(-t / 0.05))
	return _lp(y, 6000.0)


# ---------------------------------------------------------------- helpers

func _one_shot(name: String, x: PackedFloat32Array, rms_db: float) -> void:
	var fade := int(0.004 * RATE)
	for k in mini(fade, x.size()):
		x[x.size() - 1 - k] *= float(k) / fade
	_write(OUT + name, _level(x, rms_db), false)


func _zeros(n: int) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	y.resize(n)
	return y


func _mix(y: PackedFloat32Array, x: PackedFloat32Array, g: float) -> void:
	for i in mini(y.size(), x.size()):
		y[i] += x[i] * g


func _lp(x: PackedFloat32Array, hz: float, rate := RATE) -> PackedFloat32Array:
	var a := 1.0 - exp(-TAU * hz / rate)
	var s := 0.0
	var out := _zeros(x.size())
	for i in x.size():
		s += a * (x[i] - s)
		out[i] = s
	return out


func _hp(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var l := _lp(x, hz)
	for i in x.size():
		l[i] = x[i] - l[i]
	return l


func _rms(x: PackedFloat32Array) -> float:
	var acc := 0.0
	for v in x:
		acc += v * v
	return sqrt(acc / maxi(x.size(), 1))


func _peak(x: PackedFloat32Array) -> float:
	var p := 0.0
	for v in x:
		p = maxf(p, absf(v))
	return p


## Scale to `rms_db`, then cap the peak at PEAK_DB.
func _level(x: PackedFloat32Array, rms_db: float) -> PackedFloat32Array:
	var g := db_to_linear(rms_db) / maxf(_rms(x), 1e-9)
	var pk := _peak(x) * g
	if pk > db_to_linear(PEAK_DB):
		g *= db_to_linear(PEAK_DB) / pk
	for i in x.size():
		x[i] *= g
	return x


func _write(path: String, y: PackedFloat32Array, loop: bool) -> void:
	var n := y.size()
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in n:
		pcm.encode_s16(i * 2, clampi(int(roundf(y[i] * 32767.0)), -32768, 32767))
	var f := FileAccess.open(ProjectSettings.globalize_path(path), FileAccess.WRITE)
	if f == null:
		push_error("cannot write " + path)
		return
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(4 + 24 + 8 + pcm.size() + (68 if loop else 0))
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(RATE)
	f.store_32(RATE * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(pcm.size())
	f.store_buffer(pcm)
	if loop:
		f.store_buffer("smpl".to_ascii_buffer())
		f.store_32(60)
		for v in [0, 0, int(1e9 / RATE), 60, 0, 0, 0, 1, 0]:
			f.store_32(v)
		for v in [0, 0, 0, n - 1, 0, 0]:  # one forward loop over the whole file
			f.store_32(v)
	f.close()
	print("wrote ", path, " (", "%.2f" % (n / float(RATE)), " s)")


## The first `count` gestures (onset = the 50 ms RMS rising past -40 dBFS after a quiet gap).
func _slices(key: String, count: int, len_s: float, lp_hz: float, hp_hz: float, rms_db: float, pattern: String) -> void:
	var w := _open(key)
	if w.is_empty():
		return
	var x := _read(w, 0.0, 60.0)
	var blk := RATE / 20
	var quiet := 10
	var made := 0
	var b := 0
	while b * blk + blk < x.size() and made < count:
		var r := _rms(x.slice(b * blk, (b + 1) * blk))
		if r > db_to_linear(-40.0) and quiet >= 6:
			var at := maxi(b * blk - blk * 2, 0)
			var seg := x.slice(at, mini(at + int(len_s * RATE), x.size()))
			seg = _lp(_hp(seg, hp_hz), lp_hz)
			var fin := int(0.02 * RATE)
			for k in fin:
				seg[k] *= float(k) / fin
			var fout := int(0.4 * RATE)
			for k in fout:
				seg[seg.size() - 1 - k] *= sin(float(k) / fout * PI * 0.5)
			made += 1
			_write(OUT + pattern % made, _level(seg, rms_db), false)
			b += int(len_s * 20.0)
			quiet = 0
			continue
		quiet = quiet + 1 if r < db_to_linear(-50.0) else (quiet if quiet >= 6 else 0)
		b += 1


## Refill: water poured gently into a tank. Low round bubbles (glugs, often in little clusters) over a
## soft, dark flow bed. Seamless: bubbles wrap around the loop end, the bed is filtered circularly.
func _pour() -> PackedFloat32Array:
	var n := int(3.0 * RATE)
	var y := _zeros(n)
	var t := 0.0
	while t < 3.0:
		var cluster := 1 + (_rng.randi() % 3)
		var f0 := _rng.randf_range(260.0, 560.0)
		for c in cluster:
			var f := f0 * _rng.randf_range(0.9, 1.25)
			_bubble_at(y, int((t + c * _rng.randf_range(0.02, 0.05)) * RATE), f, _rng.randf_range(0.025, 0.05), _rng.randf_range(0.35, 1.0))
		t += _rng.randf_range(0.06, 0.16)
	var bed := _zeros(n)
	for i in n:
		bed[i] = _rng.randf_range(-1.0, 1.0)
	bed = _circ(_circ(bed, 700.0, false), 120.0, true)
	for i in n:  # a slow swell, two cycles over the loop
		bed[i] *= 0.75 + 0.25 * sin(TAU * 2.0 * i / n)
	var g := 0.6 * _rms(y) / maxf(_rms(bed), 1e-9)
	_mix(y, bed, g)
	return _circ(y, 2600.0, false)


## One water bubble: a sine whose pitch rises as it closes (Minnaert), soft attack, written circularly.
func _bubble_at(y: PackedFloat32Array, at: int, f0: float, tau: float, amp: float) -> void:
	var n := y.size()
	var len_n := int(tau * 5.0 * RATE)
	var ph := 0.0
	for k in len_n:
		var t := float(k) / RATE
		ph += TAU * f0 * (1.0 + 1.6 * t / (tau * 5.0)) / RATE
		y[(at + k) % n] += amp * sin(ph) * exp(-t / tau) * (1.0 - exp(-t / 0.003))


## Mower: a soft whir. A low hum, its harmonics and a band of air chopped at the blade rate.
## Every partial makes whole cycles over the 2 s loop (seamless).
func _mower() -> PackedFloat32Array:
	var dur := 2.0
	var n := int(dur * RATE)
	var y := _zeros(n)
	var air := _zeros(n)
	for i in n:
		air[i] = _rng.randf_range(-1.0, 1.0)
	air = _circ(_circ(air, 1400.0, false), 300.0, true)
	var blade := 36.0  # blade passes per second (whole cycles in 2 s)
	for i in n:
		var t := float(i) / RATE
		var chop := 0.55 + 0.45 * pow(0.5 + 0.5 * sin(TAU * blade * t), 2.0)
		var hum := sin(TAU * 108.0 * t) + 0.35 * sin(TAU * 216.0 * t + 0.4) + 0.12 * sin(TAU * 324.0 * t + 1.1)
		y[i] = 0.35 * hum * (0.9 + 0.1 * sin(TAU * blade * t)) + 1.4 * air[i] * chop
	return _circ(y, 3200.0, false)


## Grass snip: a crisp but soft tick of cut blades with a tiny rustle tail.
func _snip() -> PackedFloat32Array:
	var n := int(0.09 * RATE)
	var y := _zeros(n)
	var cuts := 1 + (_rng.randi() % 2)
	for c in cuts:
		var at := int(_rng.randf_range(0.0, 0.025) * RATE)
		var tau := _rng.randf_range(0.004, 0.008)
		for k in n - at:
			var t := float(k) / RATE
			y[at + k] += _rng.randf_range(-1.0, 1.0) * exp(-t / tau) * (1.0 - exp(-t / 0.0004))
	for k in n:  # rustle
		var t := float(k) / RATE
		y[k] += 0.12 * _rng.randf_range(-1.0, 1.0) * exp(-t / 0.03)
	return _lp(_hp(y, 1800.0), 6500.0)


## One-pole filter run circularly: three passes, keep the middle one (seamless loops).
func _circ(x: PackedFloat32Array, hz: float, high: bool) -> PackedFloat32Array:
	var n := x.size()
	var a := 1.0 - exp(-TAU * hz / RATE)
	var lp := 0.0
	var out := _zeros(n)
	for pass_i in 3:
		for i in n:
			lp += a * (x[i] - lp)
			if pass_i == 1:
				out[i] = x[i] - lp if high else lp
	return out


## Vacuum grit: dry, hard little pebbles hitting a plastic tube (human: "molhado" before). Sharp
## 0.3 ms clicks with a stiff, very short high-mid "tac" resonance (< 1 ms), no low body, no tail.
func _grit() -> PackedFloat32Array:
	var n := int(0.02 * RATE)
	var y := _zeros(n)
	var hits := 1 + int(_rng.randf() < 0.4)
	for h in hits:
		var at := int(_rng.randf_range(0.003, 0.009) * RATE) * h
		var f := _rng.randf_range(3200.0, 5600.0)
		var amp := 1.0 if h == 0 else _rng.randf_range(0.4, 0.75)
		for k in mini(int(0.006 * RATE), n - at):
			var t := float(k) / RATE
			var click := _rng.randf_range(-1.0, 1.0) * exp(-t / 0.0003)
			var tac := 0.8 * sin(TAU * f * t) * exp(-t / 0.0008)
			y[at + k] += amp * (click + tac)
	return _lp(_hp(_hp(y, 1800.0), 1800.0), 9500.0)


## Bigger pebble: the same dry click, a lower "toc" (1.1-2 kHz), still almost no tail or low body.
func _grit_low() -> PackedFloat32Array:
	var n := int(0.02 * RATE)
	var y := _zeros(n)
	var f := _rng.randf_range(1100.0, 2000.0)
	for k in int(0.008 * RATE):
		var t := float(k) / RATE
		var click := 0.7 * _rng.randf_range(-1.0, 1.0) * exp(-t / 0.0003)
		var toc := sin(TAU * f * t) * exp(-t / 0.0011)
		y[k] += click + toc
	return _lp(_hp(_hp(y, 700.0), 700.0), 7000.0)


## Rag squeak ("nhaque"): a damp cloth stick-slipping on a smooth hard floor. A bright, buzzy tone
## (stick-slip pulses, rich harmonics) that bends up then settles, with a breathy cloth rub under it.
## `back` = the return stroke: a little lower and shorter.
func _squeak(back: bool) -> PackedFloat32Array:
	var dur := _rng.randf_range(0.13, 0.17) * (0.85 if back else 1.0)
	var n := int(dur * RATE)
	var y := _zeros(n)
	var f0 := _rng.randf_range(620.0, 820.0) * (0.85 if back else 1.0)
	var ph := 0.0
	for k in n:
		var t := float(k) / n
		var f := f0 * (1.0 + 0.35 * sin(PI * minf(t * 1.3, 1.0)) + 0.03 * _rng.randf_range(-1.0, 1.0))
		ph += TAU * f / RATE
		# stick-slip: a sharp pulse train (sum of a few harmonics, fading higher ones)
		var s := 0.0
		for h in range(1, 7):
			s += sin(ph * h) / pow(h, 1.1)
		var env := pow(sin(PI * t), 0.6) * (1.0 - 0.3 * t)
		y[k] = s * env * (0.85 + 0.15 * _rng.randf())
	var rub := _zeros(n)
	for k in n:
		rub[k] = _rng.randf_range(-1.0, 1.0) * pow(sin(PI * float(k) / n), 1.5)
	_mix(y, _lp(_hp(rub, 1500.0), 5000.0), 0.25)
	return _lp(_hp(y, 400.0), 6000.0)


## Hop take-off: a cute springy "pup/boing". A round sine that springs up in pitch with a little
## wobble that settles (a toy spring), soft attack, short.
func _boing() -> PackedFloat32Array:
	var dur := _rng.randf_range(0.16, 0.2)
	var n := int(dur * RATE)
	var y := _zeros(n)
	var f0 := _rng.randf_range(260.0, 320.0)
	var ph := 0.0
	for k in n:
		var t := float(k) / RATE
		var rise := 1.0 + 1.3 * (1.0 - exp(-t / 0.03))            # springs up
		var wob := 1.0 + 0.06 * sin(TAU * 22.0 * t) * exp(-t / 0.06)  # toy-spring wobble, settling
		ph += TAU * f0 * rise * wob / RATE
		var env := (1.0 - exp(-t / 0.004)) * exp(-t / 0.07)
		y[k] = (sin(ph) + 0.15 * sin(2.0 * ph)) * env
	return _lp(y, 4000.0)


## Hop landing: a soft little thud (a falling low tone and a muffled tap), no ring.
func _land() -> PackedFloat32Array:
	var n := int(0.09 * RATE)
	var y := _zeros(n)
	var f0 := _rng.randf_range(130.0, 160.0)
	var ph := 0.0
	for k in n:
		var t := float(k) / RATE
		ph += TAU * f0 * (1.0 - 0.45 * minf(t / 0.05, 1.0)) / RATE
		var env := (1.0 - exp(-t / 0.002)) * exp(-t / 0.025)
		y[k] = sin(ph) * env + 0.35 * _rng.randf_range(-1.0, 1.0) * exp(-t / 0.006)
	return _lp(_hp(y, 50.0), 1600.0)


## Tank empty (human: one cue for every liquid): a dry sputter (three short air puffs, fading, no water)
## then a soft falling two-note "boop-bup". Short and gentle: it repeats only on the next press.
func _empty() -> PackedFloat32Array:
	var n := int(0.42 * RATE)
	var y := _zeros(n)
	var air := _zeros(n)
	for k in n:
		air[k] = _rng.randf_range(-1.0, 1.0)
	air = _lp(_hp(air, 900.0), 3200.0)
	for j in 3:  # puffs at 0, 55, 120 ms, each weaker
		var at := int([0.0, 0.055, 0.12][j] * RATE)
		var g: float = [1.0, 0.6, 0.35][j]
		for k in int(0.04 * RATE):
			if at + k < n:
				var t := float(k) / RATE
				y[at + k] += air[at + k] * g * (1.0 - exp(-t / 0.002)) * exp(-t / 0.012)
	for j in 2:  # boop (E5) then bup (B4), marimba-soft
		var at := int((0.19 + 0.09 * j) * RATE)
		var f: float = [659.0, 494.0][j]
		var ph := 0.0
		for k in n - at:
			var t := float(k) / RATE
			ph += TAU * f * (1.0 - 0.04 * minf(t / 0.08, 1.0)) / RATE
			var env := (1.0 - exp(-t / 0.003)) * exp(-t / 0.05)
			y[at + k] += 0.55 * (sin(ph) + 0.12 * sin(3.0 * ph)) * env
	return _lp(y, 5000.0)
