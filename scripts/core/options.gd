class_name Options
extends RefCounted
## Player options saved in user://options.cfg: master and music volume (0..1) and fullscreen.
## The main menu edits them; `apply()` pushes them to the audio buses and the window.

const PATH := "user://options.cfg"

static var master := 1.0
static var music := 1.0
static var fullscreen := false


static func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	master = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
	music = clampf(float(cfg.get_value("audio", "music", 1.0)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("video", "fullscreen", false))


static func save_file() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master)
	cfg.set_value("audio", "music", music)
	cfg.set_value("video", "fullscreen", fullscreen)
	return cfg.save(PATH)


## Audio buses and window. `window` false (tests, headless) skips the window mode.
static func apply(window := true) -> void:
	_set_bus(&"Master", master)
	Radio._ensure_bus()
	_set_bus(Radio.BUS, music)
	if window:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


static func _set_bus(bus: StringName, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i != -1:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)


## Read / write one option by name (&"master", &"music", &"fullscreen").
static func value(prop: StringName) -> Variant:
	match prop:
		&"master":
			return master
		&"music":
			return music
		_:
			return fullscreen


static func assign(prop: StringName, v: Variant) -> void:
	match prop:
		&"master":
			master = v
		&"music":
			music = v
		_:
			fullscreen = v
