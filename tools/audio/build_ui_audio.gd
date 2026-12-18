extends SceneTree
## Builds the menu UI sound set into res://assets/audio/ui/sfx/ (44.1 kHz mono 16-bit), all
## synthesised here (own work, no third-party material). One soft, cozy palette: a wooden "marimba"
## voice (sine + quick-dying 4th partial + felt click) and a small glass "bell" voice, notes from a
## C-major pentatonic so every sting sits together. Played by scripts/audio/ui_sfx.gd (UiSfx).
##
##   godot --headless --path . -s res://tools/audio/build_ui_audio.gd

const RATE := 44100
const OUT := "res://assets/audio/ui/sfx/"
const PEAK_DB := -1.0

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 2412
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("nav", _seq([[0.0, &"m", _hz(84), 0.5]], 0.09), -30.0)                       # C6 tick
	_save("tab", _seq([[0.0, &"m", _hz(79), 0.7], [0.045, &"m", _hz(84), 0.8]], 0.2), -28.0)
	_save("confirm", _seq([[0.0, &"m", _hz(76), 0.8], [0.07, &"b", _hz(88), 0.7]], 0.45), -26.0)
	_save("back", _seq([[0.0, &"m", _hz(79), 0.7], [0.07, &"m", _hz(72), 0.8]], 0.3), -28.0)
	_save("hold_done", _thunk(), -24.0)
	_save("locked", _locked(), -28.0)
	_save("purchase", _coin(2), -26.0)
	_save("coin_tick", _seq([[0.0, &"b", _hz(91), 0.6]], 0.12), -32.0)
	var star_notes := [79, 81, 84, 86, 88]  # G A C D E: ascending pentatonic
	for i in 5:
		_save("star_%d" % (i + 1), _star(_hz(star_notes[i])), -26.0)
	_save("tada", _tada(), -24.0)
	_save("gacha_shake", _shake(), -27.0)
	_save("gacha_open", _pop(), -25.0)
	_save("rarity_common", _seq([[0.0, &"m", _hz(72), 0.7], [0.09, &"m", _hz(76), 0.8]], 0.5), -27.0)
	_save("rarity_rare", _seq([[0.0, &"m", _hz(72), 0.7], [0.08, &"m", _hz(76), 0.7], [0.16, &"b", _hz(79), 0.8]], 0.8), -26.0)
	_save("rarity_epic", _seq([[0.0, &"m", _hz(72), 0.6], [0.07, &"m", _hz(76), 0.6], [0.14, &"m", _hz(79), 0.7],
		[0.21, &"b", _hz(84), 0.9], [0.21, &"b", _hz(88), 0.4]], 1.2), -25.0)
	_save("rarity_legendary", _legendary(), -24.0)
	_save("token", _seq([[0.0, &"b", _hz(86), 0.6], [0.06, &"b", _hz(93), 0.7]], 0.4, true), -28.0)
	_write(OUT + "hold_loop.wav", _level(_hold_loop(), -30.0), true)
	quit()


# ---------------------------------------------------------------- voices

func _hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


## Notes [[t, voice, hz, amp], ...] over `dur` s; voice &"m" marimba, &"b" bell. `sparkle` adds
## a faint high shimmer tail.
func _seq(notes: Array, dur: float, sparkle := false) -> PackedFloat32Array:
	var y := _zeros(int(dur * RATE))
	for nt: Array in notes:
		var at := int(float(nt[0]) * RATE)
		if nt[1] == &"m":
			_marimba(y, at, nt[2], nt[3])
		else:
			_bell(y, at, nt[2], nt[3])
	if sparkle:
		_shimmer(y, int(0.05 * RATE), 0.25)
	return y


func _marimba(y: PackedFloat32Array, at: int, f: float, amp: float) -> void:
	for k in y.size() - at:
		var t := float(k) / RATE
		var env := (1.0 - exp(-t / 0.002)) * exp(-t / 0.09)
		var v := sin(TAU * f * t) + 0.35 * sin(TAU * f * 4.0 * t) * exp(-t / 0.012)
		v += 0.25 * _rng.randf_range(-1.0, 1.0) * exp(-t / 0.0015)  # felt mallet click
		y[at + k] += amp * v * env


func _bell(y: PackedFloat32Array, at: int, f: float, amp: float) -> void:
	for k in y.size() - at:
		var t := float(k) / RATE
		var env := (1.0 - exp(-t / 0.002)) * exp(-t / 0.22)
		var v := sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.76 * t) * exp(-t / 0.06) + 0.12 * sin(TAU * f * 5.4 * t) * exp(-t / 0.03)
		y[at + k] += amp * v * env


## Faint glassy glitter: a few tiny random high bell taps.
func _shimmer(y: PackedFloat32Array, from: int, amp: float) -> void:
	for i in 6:
		var at := from + int(_rng.randf_range(0.0, 0.25) * RATE)
		if at < y.size():
			_bell(y, at, _rng.randf_range(2600.0, 4200.0), amp * _rng.randf_range(0.3, 1.0))


# ---------------------------------------------------------------- specific sounds

## Hold complete: a soft low wooden "thunk" with a little body (not a hit, a settle).
func _thunk() -> PackedFloat32Array:
	var n := int(0.25 * RATE)
	var y := _zeros(n)
	var ph := 0.0
	for k in n:
		var t := float(k) / RATE
		ph += TAU * 180.0 * (1.0 + 0.6 * exp(-t / 0.01)) / RATE
		y[k] = sin(ph) * (1.0 - exp(-t / 0.002)) * exp(-t / 0.06)
		y[k] += 0.3 * _rng.randf_range(-1.0, 1.0) * exp(-t / 0.004)
	_marimba(y, int(0.01 * RATE), _hz(60), 0.5)
	return _lp(y, 2500.0)


## Locked / denied: two muted low taps a semitone apart, felt-damped (gentle "nope").
func _locked() -> PackedFloat32Array:
	var y := _zeros(int(0.3 * RATE))
	_marimba(y, 0, _hz(55), 0.8)
	_marimba(y, int(0.1 * RATE), _hz(54), 0.8)
	return _lp(y, 1400.0)


## Coin clink(s): small metal discs touching (inharmonic partials, quick).
func _coin(hits: int) -> PackedFloat32Array:
	var y := _zeros(int(0.5 * RATE))
	for h in hits:
		var at := int(h * 0.07 * RATE)
		var f := _rng.randf_range(2300.0, 2700.0)
		for k in y.size() - at:
			var t := float(k) / RATE
			var env := (1.0 - exp(-t / 0.0008)) * exp(-t / 0.12)
			var v := sin(TAU * f * t) + 0.6 * sin(TAU * f * 1.48 * t) * exp(-t / 0.05) + 0.4 * sin(TAU * f * 2.31 * t) * exp(-t / 0.03)
			y[at + k] += (1.0 if h == 0 else 0.7) * v * env
	return _lp(y, 9000.0)


## Star pop: a soft bubble pop into a bell note.
func _star(f: float) -> PackedFloat32Array:
	var y := _zeros(int(0.5 * RATE))
	var ph := 0.0
	for k in int(0.03 * RATE):
		var t := float(k) / RATE
		ph += TAU * (500.0 + 2500.0 * t / 0.03) / RATE
		y[k] += 0.5 * sin(ph) * exp(-t / 0.01)
	_bell(y, int(0.015 * RATE), f, 0.9)
	_shimmer(y, int(0.03 * RATE), 0.12)
	return y


## Results "ta-da": a quick rising arpeggio landing on a warm chord.
func _tada() -> PackedFloat32Array:
	var y := _zeros(int(1.5 * RATE))
	var arp := [72, 76, 79]
	for i in arp.size():
		_marimba(y, int(i * 0.07 * RATE), _hz(arp[i]), 0.6)
	var land := int(0.24 * RATE)
	for m: int in [72, 76, 79, 84]:
		_bell(y, land, _hz(m), 0.45)
		_marimba(y, land, _hz(m - 12), 0.25)
	_shimmer(y, land, 0.18)
	return y


## Gacha box shake: a small cardboard box with something inside, shaken ~11 times a second.
func _shake() -> PackedFloat32Array:
	var n := int(0.7 * RATE)
	var y := _zeros(n)
	var t0 := 0.0
	while t0 < 0.62:
		var at := int(t0 * RATE)
		var amp := _rng.randf_range(0.6, 1.0)
		for k in mini(int(0.03 * RATE), n - at):
			var t := float(k) / RATE
			y[at + k] += amp * _rng.randf_range(-1.0, 1.0) * exp(-t / 0.006)
		_marimba(y, at, _rng.randf_range(380.0, 520.0), 0.15)  # the toy inside knocks
		t0 += _rng.randf_range(0.075, 0.1)
	return _lp(_hp(y, 250.0), 3000.0)


## Gacha open: a soft cork-like "pop" (low to high chirp) with a puff of air.
func _pop() -> PackedFloat32Array:
	var n := int(0.25 * RATE)
	var y := _zeros(n)
	var ph := 0.0
	for k in int(0.06 * RATE):
		var t := float(k) / RATE
		ph += TAU * (250.0 + 1300.0 * pow(t / 0.06, 0.6)) / RATE
		y[k] += sin(ph) * (1.0 - exp(-t / 0.001)) * exp(-t / 0.02)
	var air := _zeros(n)
	for k in n:
		air[k] = _rng.randf_range(-1.0, 1.0) * exp(-float(k) / RATE / 0.05)
	_mix(y, _lp(_hp(air, 800.0), 4000.0), 0.25)
	return y


## Legendary: a longer arpeggio up two octaves, a full bell chord and a sparkle tail.
func _legendary() -> PackedFloat32Array:
	var y := _zeros(int(2.0 * RATE))
	var arp := [72, 76, 79, 84, 88, 91]
	for i in arp.size():
		_bell(y, int(i * 0.06 * RATE), _hz(arp[i]), 0.5)
	var land := int(0.4 * RATE)
	for m: int in [72, 79, 84, 88, 96]:
		_bell(y, land, _hz(m), 0.4)
	_marimba(y, land, _hz(48), 0.4)
	_shimmer(y, land, 0.25)
	_shimmer(y, land + int(0.25 * RATE), 0.18)
	return y


## Hold-ring charging: a soft airy hum (two detuned sines + light breath) with a gentle tremolo;
## every partial makes whole cycles over the 1 s loop. UiSfx raises its pitch with the progress.
func _hold_loop() -> PackedFloat32Array:
	var n := RATE
	var y := _zeros(n)
	for k in n:
		var t := float(k) / RATE
		var trem := 0.8 + 0.2 * sin(TAU * 6.0 * t)
		y[k] = trem * (sin(TAU * 523.0 * t) + 0.6 * sin(TAU * 527.0 * t) + 0.2 * sin(TAU * 1046.0 * t))
	var breath := _zeros(n)
	for k in n:
		breath[k] = _rng.randf_range(-1.0, 1.0)
	breath = _circ(_circ(breath, 3000.0, false), 900.0, true)
	_mix(y, breath, 0.15)
	return y


# ---------------------------------------------------------------- helpers

func _save(name: String, x: PackedFloat32Array, rms_db: float) -> void:
	var fade := int(0.006 * RATE)
	for k in mini(fade, x.size()):
		x[x.size() - 1 - k] *= float(k) / fade
	_write(OUT + name + ".wav", _level(x, rms_db), false)


func _zeros(n: int) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	y.resize(n)
	return y


func _mix(y: PackedFloat32Array, x: PackedFloat32Array, g: float) -> void:
	for i in mini(y.size(), x.size()):
		y[i] += x[i] * g


func _lp(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var a := 1.0 - exp(-TAU * hz / RATE)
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
		for v in [0, 0, 0, n - 1, 0, 0]:
			f.store_32(v)
	f.close()
	print("wrote ", path, " (", "%.2f" % (n / float(RATE)), " s)")
