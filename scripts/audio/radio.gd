class_name Radio
extends Node
## Background music as switchable radio stations (human). Stations are plain data (STATIONS): a
## name and a track list; tracks play in order and the next starts when one ends (wraps around).
## RADIO_PREV / RADIO_NEXT (d-pad left/right, C/V) switch station with a short fade out / fade in.
## Plays on the "Music" bus (created here when the project has none), quiet.
## A station with no tracks (or a track whose file is missing) is silent, never an error.
## Attach once the level is built:  Radio.attach(level)
## The now-playing card (NowPlaying) listens to `changed`.

signal changed(station: String, title: String, artist: String, off: bool)

const GROUP := &"radio"
const BUS := &"Music"
const VOLUME_DB := -18.0
const FADE_OUT := 0.35
const FADE_IN := 0.6
const SILENT_DB := -60.0

## Add music here (files under res://assets/audio/music/, licence in assets/audio/LICENSES.md).
## Track: {path, title, artist, repeat = plays in a row (optional, short loops)}. An empty list is allowed.
## Imports must NOT loop: the next track starts on `finished` (a looping stream never ends).
const STATIONS: Array[Dictionary] = [
	# "off" station (human): in the d-pad cycle like any other; music fades out, the card shows a muted note
	{name = "Rádio desligado", off = true, tracks = []},
	{name = "Rádio Cozy", tracks = [
		# CC0, OpenGameArt (assets/audio/LICENSES.md); Pro Sensory asks for credit (Alex McCulloch)
		{path = "res://assets/audio/music/chill_lofi_inspired.ogg", title = "Chill Lofi Inspired", artist = "omfgdude"},
		{path = "res://assets/audio/music/chill_loopable.mp3", title = "Chill (Loopable)", artist = "Pro Sensory", repeat = 2},
		{path = "res://assets/audio/music/lofi_hip_hop_loop.ogg", title = "Lofi Hip Hop Loop", artist = "omfgdude", repeat = 2},
	]},
	{name = "Rádio Purrple Cat", tracks = [
		# "Cat Nap" (2019) by Purrple Cat, CC BY 4.0 (credit in assets/audio/LICENSES.md)
		{path = "res://assets/audio/music/purrple_cat/01_cat_nap.mp3", title = "Cat Nap", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/02_treat_time.mp3", title = "Treat Time", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/03_purr_box.mp3", title = "Purr Box", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/04_cat_nip_daze.mp3", title = "Cat Nip Daze", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/05_cardboard_box_adventure.mp3", title = "Cardboard Box Adventure", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/06_empty_food_bowl.mp3", title = "Empty Food Bowl", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/07_bird_watching.mp3", title = "Bird Watching", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/08_the_red_dot.mp3", title = "The Red Dot", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/09_ball_of_yarn.mp3", title = "Ball of Yarn", artist = "Purrple Cat"},
		{path = "res://assets/audio/music/purrple_cat/10_wispy_whiskers.mp3", title = "Wispy Whiskers", artist = "Purrple Cat"},
	]},
	{name = "Rádio Synthwave", tracks = [
		# Nihilore ogg loop collection, CC BY 4.0 (credit in assets/audio/LICENSES.md); alt edits
		# (closest_strangers_shortened, the_author_never_dies_no_intro_or_outro) are on disk, not listed
		{path = "res://assets/audio/music/nihilore/a_different_world_by_night.ogg", title = "A different world by night", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/a_melody_for_those_who_seek_truth.ogg", title = "A Melody for Those Who Seek Truth", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/a_sense_of_purpose.ogg", title = "A sense of purpose", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/artifice.ogg", title = "Artifice", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/behind_the_mask.ogg", title = "behind the mask", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/brocken_spectre.ogg", title = "Brocken Spectre", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/building_nests_in_the_ruins.ogg", title = "Building Nests In The Ruins", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/bush_week.ogg", title = "Bush Week", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/closest_strangers_normal.ogg", title = "Closest Strangers", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/democide.ogg", title = "Democide", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/endless_blue.ogg", title = "Endless Blue", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/fatigue.ogg", title = "Fatigue", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/glimmer.ogg", title = "Glimmer", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/healing.ogg", title = "Healing", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/hedgehog_s_dilemma.ogg", title = "Hedgehog's Dilemma", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/kadupul.ogg", title = "Kadupul", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/loop.ogg", title = "Loop", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/moonlit_skyline.ogg", title = "Moonlit Skyline", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/oblivious.ogg", title = "Oblivious", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/our_ships_line_the_ocean_floor.ogg", title = "Our Ships Line The Ocean Floor", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/panthalassa.ogg", title = "Panthalassa", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/resistentialism.ogg", title = "Resistentialism", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/the_author_never_dies.ogg", title = "The Author Never Dies", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/the_other_side.ogg", title = "The Other Side", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/the_water_and_the_well.ogg", title = "The Water and the Well", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/there_s_garbage_in_the_mariana_trench.ogg", title = "There's Garbage In The Mariana Trench", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/we_are_already_dead_loop_edit.ogg", title = "We Are Already Dead (loop edit)", artist = "Nihilore"},
		{path = "res://assets/audio/music/nihilore/we_built_our_own_vesuvius.ogg", title = "We Built Our Own Vesuvius", artist = "Nihilore"},
	]},
]

## Parked for now (human, 2026-12-18): the much more intense Nihilore tracks, tagged Scary / Horror,
## Angry, Frantic, Industrial or Drum and Bass on nihilore.com (plus "Absolute Terror"). Not played;
## files stay on disk and in LICENSES.md. To bring one back, move its line into "Rádio Synthwave".
const PARKED_TRACKS: Array[Dictionary] = [
	{path = "res://assets/audio/music/nihilore/a_tremendous_thing.ogg", title = "a tremendous thing", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/absolute_terror.ogg", title = "Absolute Terror", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/an_honest_mistake.ogg", title = "An Honest Mistake", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/an_unwavering_will.ogg", title = "An Unwavering Will", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/b1_66er.ogg", title = "B1-66ER", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/cathedral.ogg", title = "Cathedral", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/disconnected.ogg", title = "Disconnected", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/dissent.ogg", title = "Dissent", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/do_not_look_back.ogg", title = "do not look back", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/failures_of_infinity.ogg", title = "Failures of Infinity", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/hunger.ogg", title = "Hunger", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/in_the_belly_of_the_whale.ogg", title = "in the belly of the whale", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/lore.ogg", title = "Lore", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/monolithic.ogg", title = "Monolithic", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/motion_blur.ogg", title = "Motion Blur", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/send_help.ogg", title = "Send Help", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/something_meaningful.ogg", title = "Something Meaningful", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/terminant.ogg", title = "Terminant", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/violence.ogg", title = "Violence", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/wake_up_and_smell_the_ashes.ogg", title = "Wake Up And Smell The Ashes", artist = "Nihilore"},
	{path = "res://assets/audio/music/nihilore/where_there_is_no_darkness.ogg", title = "Where there is no darkness", artist = "Nihilore"},
]

var stations: Array[Dictionary] = STATIONS.duplicate(true)  ## tests may swap this before _ready
var station := 0
var track := 0
var _plays := 0  ## times the current track already played (repeat)
var _player: AudioStreamPlayer
var _tween: Tween


static func attach(level: Node) -> Radio:
	var r := Radio.new()
	r.name = "Radio"
	level.add_child(r)
	return r


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # music keeps playing in the pause menu (human)
	add_to_group(GROUP)
	# start on the first real station (not "off")
	for i in stations.size():
		if not stations[i].get("off", false):
			station = i
			break
	_ensure_bus()
	_player = AudioStreamPlayer.new()
	_player.bus = BUS
	_player.volume_db = SILENT_DB
	add_child(_player)
	_player.finished.connect(_on_finished)
	_start(0.0)


static func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Master")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or TimeFlow.is_held():  # no station changes under a menu / the pause (human)
		return
	if event.is_action_pressed(GameInput.RADIO_NEXT):
		switch_station(1)
	elif event.is_action_pressed(GameInput.RADIO_PREV):
		switch_station(-1)


func switch_station(step: int) -> void:
	if stations.is_empty():
		return
	station = posmod(station + step, stations.size())
	track = 0
	_plays = 0
	_fade_to_current()


## Now playing: {station, title, artist, off} ("" title when the station has nothing to play).
func now() -> Dictionary:
	if stations.is_empty():
		return {station = "", title = "", artist = "", off = true}
	var st: Dictionary = stations[station]
	var tr := _track_info()
	return {station = st.get("name", ""), title = tr.get("title", ""), artist = tr.get("artist", ""), off = st.get("off", false)}


func _track_info() -> Dictionary:
	var list: Array = stations[station].get("tracks", [])
	if list.is_empty():
		return {}
	return list[track % list.size()]


func _fade_to_current() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if _player.playing:
		_tween.tween_property(_player, "volume_db", SILENT_DB, FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_start.bind(FADE_IN))


func _start(fade: float) -> void:
	_player.stop()
	var info := now()
	var tr := _track_info()
	var stream: AudioStream = null
	var path: String = tr.get("path", "")
	if path != "" and ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	_player.stream = stream
	changed.emit(info.station, info.title, info.artist, info.off)
	if stream == null:
		return  # empty station / placeholder: silence, the card still shows the station
	_player.volume_db = SILENT_DB if fade > 0.0 else VOLUME_DB
	_player.play()
	if fade > 0.0:
		if _tween:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(_player, "volume_db", VOLUME_DB, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_player.volume_db = SILENT_DB
		_tween = create_tween()
		_tween.tween_property(_player, "volume_db", VOLUME_DB, FADE_IN * 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _on_finished() -> void:
	var list: Array = stations[station].get("tracks", []) if not stations.is_empty() else []
	if list.is_empty():
		return
	_plays += 1
	if _plays < int(list[track % list.size()].get("repeat", 1)):
		_player.play()  # same track again, no card pop
		return
	_plays = 0
	track = (track + 1) % list.size()
	_start(0.05)
