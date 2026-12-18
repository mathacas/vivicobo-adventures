class_name UiSfx
extends Node
## Menu UI sounds, no autoload: call the statics from anywhere; the first call parks one player
## node under the tree root (process mode ALWAYS, so menus in pause still click).
##   UiSfx.play(&"confirm")               one-shot by name (NAMES)
##   UiSfx.star(i)                        star pop i = 0..4 (ascending)
##   UiSfx.count_tick(i, n)               coin count-up tick i of n (pitch rises across the count)
##   UiSfx.rarity(tier)                   gacha sting, tier 0 common .. 3 legendary
##   UiSfx.hold_start() / hold_progress(t 0..1) / hold_stop(done)   hold-ring charge loop (+ "thunk" when done)
## Files: assets/audio/ui/sfx/ (synthesised by tools/audio/build_ui_audio.gd, own work).

const DIR := "res://assets/audio/ui/sfx/"
## name -> [file, volume dB]. Mixed soft: these sit under the music.
const NAMES := {
	&"nav": ["nav", -16.0],               # moving the selection
	&"tab": ["tab", -15.0],               # tab / page switch
	&"confirm": ["confirm", -13.0],
	&"back": ["back", -14.0],
	&"hold_done": ["hold_done", -11.0],   # hold-ring complete "thunk"
	&"locked": ["locked", -13.0],         # locked / denied
	&"purchase": ["purchase", -12.0],     # coin clink
	&"coin_tick": ["coin_tick", -18.0],   # count-up tick (use count_tick for the rising pitch)
	&"star_1": ["star_1", -12.0], &"star_2": ["star_2", -12.0], &"star_3": ["star_3", -12.0],
	&"star_4": ["star_4", -12.0], &"star_5": ["star_5", -12.0],
	&"tada": ["tada", -11.0],             # results
	&"gacha_shake": ["gacha_shake", -13.0],
	&"gacha_open": ["gacha_open", -12.0],
	&"rarity_common": ["rarity_common", -13.0],
	&"rarity_rare": ["rarity_rare", -12.0],
	&"rarity_epic": ["rarity_epic", -11.0],
	&"rarity_legendary": ["rarity_legendary", -10.0],
	&"token": ["token", -13.0],           # "+N" tokens
}
const RARITIES := [&"rarity_common", &"rarity_rare", &"rarity_epic", &"rarity_legendary"]
const HOLD_DB := -20.0
const POOL := 8

static var _inst: UiSfx
static var _cache := {}

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _hold: AudioStreamPlayer
var _hold_tween: Tween
var _pending: Array = []  ## calls made before the node entered the tree


static func play(id: StringName, pitch := 1.0, extra_db := 0.0) -> void:
	var me := _me()
	if me:
		me._play(id, pitch, extra_db)


static func star(i: int) -> void:
	play(StringName("star_%d" % (clampi(i, 0, 4) + 1)))


## Rises about an octave across the whole count; a touch of random so long counts do not buzz.
static func count_tick(i: int, n: int) -> void:
	var u := clampf(float(i) / maxf(float(n - 1), 1.0), 0.0, 1.0)
	play(&"coin_tick", pow(2.0, u) * randf_range(0.98, 1.02))


static func rarity(tier: int) -> void:
	play(RARITIES[clampi(tier, 0, RARITIES.size() - 1)])


static func hold_start() -> void:
	var me := _me()
	if me:
		me._hold_set(true, 0.0)


static func hold_progress(t: float) -> void:
	var me := _me()
	if me and me._hold:
		me._hold.pitch_scale = lerpf(0.85, 1.5, clampf(t, 0.0, 1.0))


## done = the hold completed (plays the "thunk"); false = let go early (just fades).
static func hold_stop(done := false) -> void:
	var me := _me()
	if me:
		me._hold_set(false, 0.0)
		if done:
			me._play(&"hold_done", 1.0, 0.0)


static func _me() -> UiSfx:
	if is_instance_valid(_inst):
		return _inst
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_inst = UiSfx.new()
	_inst.name = "UiSfx"
	tree.root.add_child.call_deferred(_inst)  # safe even when called from another node's _ready
	return _inst


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		_pool.append(p)
		add_child(p)
	_hold = AudioStreamPlayer.new()
	_hold.volume_db = -60.0
	add_child(_hold)


func _ready() -> void:
	for c: Callable in _pending:
		c.call()
	_pending.clear()


func _play(id: StringName, pitch: float, extra_db: float) -> void:
	if not is_inside_tree():
		_pending.append(_play.bind(id, pitch, extra_db))
		return
	var s := _stream(id)
	if s == null:
		push_warning("UiSfx: unknown sound %s" % id)
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = s
	p.volume_db = float(NAMES[id][1]) + extra_db
	p.pitch_scale = pitch
	p.play()


func _hold_set(on: bool, _t: float) -> void:
	if not is_inside_tree():
		_pending.append(_hold_set.bind(on, _t))
		return
	if _hold_tween:
		_hold_tween.kill()
	_hold_tween = create_tween()
	if on:
		if _hold.stream == null:
			_hold.stream = load(DIR + "hold_loop.wav")
		_hold.pitch_scale = 0.85
		if not _hold.playing:
			_hold.volume_db = -40.0
			_hold.play()
		_hold_tween.tween_property(_hold, "volume_db", HOLD_DB, 0.12).set_ease(Tween.EASE_OUT)
	else:
		_hold_tween.tween_property(_hold, "volume_db", -50.0, 0.15).set_ease(Tween.EASE_IN)
		_hold_tween.tween_callback(_hold.stop)


static func _stream(id: StringName) -> AudioStream:
	if not NAMES.has(id):
		return null
	if not _cache.has(id):
		_cache[id] = load(DIR + String(NAMES[id][0]) + ".wav")
	return _cache[id]
