class_name BugReporter
extends Node
## Ctrl+B (docs/arquitetura.md, rule 68): waits for the end of the frame, copies the root viewport
## at the project's base resolution (content_scale_size; 1 art px = 1 px; nothing here assumes
## 640x360), then opens the bug report dialog (DS: UIModal + UISketchPad, which pauses the tree).
## On `submitted` builds a BugReport (with the context and the last log lines), hands it to the
## sink and shows the result in the dialog; on error the dialog stays open with the message.
## A node of the DebugKit: debug builds only (in release it does not exist).
## The sink is whoever registered (`register_sink`: the board's GpcBug in the editor); nobody =
## the outbox (user://bug_reports/<date_time_title>/).
## Context: the kit adds commit (read from res://.git when it is there, never by calling git),
## version, os, resolution, window, screen, fps and scene; the game adds its own with
## `register_context(key, provider)` (provider() -> String: game time, player position...).
##
## Dialog contract (the DS block, bug_report_dialog.tscn):
##   open(image: Image, people: PackedStringArray)   people empty = "Assign to" hidden
##   signal submitted(report: Dictionary)            kind ("bug" / "idea"), title, text, assignee,
##                                                    tags (names from BugReport.TAGS), image
##                                                    (Image with the strokes, or null)
##   signal cancelled                                 closes it (also after the result)
##   show_error(text: String)                         the dialog stays open
##   show_done(result: Dictionary)                    optional: the result screen. result = {ok,
##       id, message, folder}. folder = "" on the board ("Task created on the board"); the
##       absolute folder in a build ("Saved in <folder>", with an "Open folder" button)
##   signal open_folder_requested(path: String)       optional: the reporter opens it (OS.shell_open)
## Without show_done the reporter posts the message on the tool snackbar and closes the dialog.
## The dialog never captures, saves, opens folders nor reads global keys.

const DIALOG_SCENE := "res://addons/gpc_debug_kit/bug_report/bug_report_dialog.tscn"
## The dialog's canvas layer: above everything but the transition (128).
const DIALOG_LAYER := 127
## The kit's UI frame (whole-number scale; plan R.6).
const UI_FRAME := "res://addons/gpc_debug_kit/kit_ui_frame.gd"

## Where reports go (null or freed = the outbox).
var sink: Object
## The default sink (tests point its folder somewhere else).
var outbox := OutboxSink.new()
## Makes the dialog (tests hand a fake one). Empty = instance DIALOG_SCENE.
var dialog_maker: Callable
## The last screenshot taken (tests read it).
var last_image: Image

## The last log lines (null in tests that build the node by hand before _ready).
var log_tail: BugLogTail

var _busy := false
var _dialog: Node
var _layer: CanvasLayer
var _providers := {}  # key -> Callable (provider() -> String)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	log_tail = BugLogTail.new()
	OS.add_logger(log_tail)


func _exit_tree() -> void:
	if log_tail:
		OS.remove_logger(log_tail)
		log_tail = null


## The game adds a line to every report's context (rule 68): provider() -> String, called when a
## report is sent. Use a method, not a lambda. Same key again = replaced.
func register_context(key: StringName, provider: Callable) -> void:
	_providers[key] = provider


func unregister_context(key: StringName) -> void:
	_providers.erase(key)


## Where and how it is now: the kit's part plus every registered provider (freed ones skipped).
func collect_context() -> Dictionary:
	var c := {
		"commit": _commit(),
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"resolution": "%dx%d" % [get_tree().root.content_scale_size.x, get_tree().root.content_scale_size.y],
		"fps": str(Engine.get_frames_per_second()),
		"scene": _scene_path(),
	}
	if DisplayServer.get_name() != "headless":
		var w := DisplayServer.window_get_size()
		c["window"] = "%dx%d%s" % [w.x, w.y, " fullscreen" if DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN else ""]
		var s := DisplayServer.screen_get_size()
		c["screen"] = "%dx%d" % [s.x, s.y]
	for key: StringName in _providers.keys():
		var p: Callable = _providers[key]
		if not p.is_valid():
			_providers.erase(key)
			continue
		c[String(key)] = str(p.call())
	return c


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_B and key.ctrl_pressed and not key.alt_pressed:
		get_viewport().set_input_as_handled()
		if not _busy:
			open_report()


## Who receives reports from now on (the board registers itself in the editor).
func register_sink(obj: Object) -> void:
	sink = obj


## The sink in use (the registered one, or the outbox).
func current_sink() -> Object:
	return sink if sink and is_instance_valid(sink) and sink.has_method(&"submit") else outbox


## The dialog is open (or opening).
func is_open() -> bool:
	return _busy


## Ctrl+B: screenshot at the end of the frame, then the dialog. Ignored while open.
func open_report() -> void:
	if _busy:
		return
	_busy = true
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame  # frame_post_draw never comes without a renderer
	else:
		await RenderingServer.frame_post_draw
	last_image = capture()
	_dialog = _make_dialog()
	if _dialog == null:
		push_warning("BugReporter: no dialog (%s is missing)" % DIALOG_SCENE)
		_busy = false
		return
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.name = "DialogLayer"
		_layer.layer = DIALOG_LAYER
		_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_layer)
		# The dialog sits in the kit's UI frame: whole-number scale in an HD / 4K game (plan R.6).
		var frame: Control = (load(UI_FRAME) as GDScript).new()
		frame.name = "Frame"
		frame.call(&"configure")  # The active skin (rule 79); pixel = no change.
		_layer.add_child(frame)
	_layer.get_node(^"Frame").add_child(_dialog)
	_dialog.tree_exited.connect(_on_dialog_gone.bind(_dialog), CONNECT_ONE_SHOT)
	var block: Variant = _dialog  # untyped: the DS block's signals (contract above)
	block.submitted.connect(_on_submitted)
	block.cancelled.connect(_on_cancelled)
	var people: Variant = current_sink().call(&"people") if current_sink().has_method(&"people") else PackedStringArray()
	_dialog.call(&"open", last_image, PackedStringArray(people) if people is PackedStringArray or people is Array else PackedStringArray())


## The root viewport as an image at the base resolution (an exact multiple is brought down with
## nearest, so 1 art px = 1 px).
func capture() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var tex := get_viewport().get_texture()
	var img := tex.get_image() if tex else null
	if img == null or img.is_empty():
		return null
	var base := get_tree().root.content_scale_size
	if base.x > 0 and base.y > 0 and img.get_width() > base.x and img.get_width() % base.x == 0 \
			and img.get_height() % base.y == 0 and img.get_width() / base.x == img.get_height() / base.y:
		img.resize(base.x, base.y, Image.INTERPOLATE_NEAREST)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


## Builds the report and hands it to the sink. Public so a test (or a fake dialog) can call it.
func submit(d: Dictionary) -> Dictionary:
	var report := BugReport.from_dialog(d, _scene_path())
	if report.title == "":
		return {"ok": false, "id": "", "message": "Write a short title first"}
	report.context = collect_context()
	if log_tail:
		report.log_lines = log_tail.lines()
	var result: Variant = current_sink().call(&"submit", report)
	if not result is Dictionary:
		return {"ok": false, "id": "", "message": "The sink did not answer"}
	return result


func _on_submitted(d: Dictionary) -> void:
	var result := submit(d)
	var message := str(result.get("message", ""))
	if result.get("ok", false):
		print("BugReporter: ", message)
		if _dialog and is_instance_valid(_dialog) and _dialog.has_method(&"show_done"):
			if _dialog.has_signal(&"open_folder_requested"):
				var block: Variant = _dialog
				if not block.open_folder_requested.is_connected(open_folder):
					block.open_folder_requested.connect(open_folder)
			_dialog.call(&"show_done", result)  # The result screen; cancelled closes it.
		else:
			UISnackbar.post_tool(self, message, UISnackbar.Kind.OK)
			_close()
	else:
		UISnackbar.post_tool(self, message, UISnackbar.Kind.ERROR)
		if _dialog and is_instance_valid(_dialog) and _dialog.has_method(&"show_error"):
			_dialog.call(&"show_error", message)


func _on_cancelled() -> void:
	_close()


func _close() -> void:
	if _dialog and is_instance_valid(_dialog):
		if _dialog.has_method(&"close"):
			_dialog.call(&"close")
		if is_instance_valid(_dialog) and not _dialog.is_queued_for_deletion():
			_dialog.queue_free()
	_dialog = null
	_busy = false


func _on_dialog_gone(which: Node) -> void:
	if which == _dialog or _dialog == null:
		_dialog = null
		_busy = false


func _make_dialog() -> Node:
	if dialog_maker.is_valid():
		return dialog_maker.call()
	if not ResourceLoader.exists(DIALOG_SCENE):
		return null
	var scene := load(DIALOG_SCENE) as PackedScene
	return scene.instantiate() if scene else null


## Opens a report folder in the system's file browser (the dialog's "Open folder").
func open_folder(path: String) -> void:
	if path != "" and DirAccess.dir_exists_absolute(path):
		OS.shell_open(path)


## The commit the project is on, read from res://.git (HEAD -> ref file or packed-refs); "" in an
## exported build (no .git). Never calls git.
func _commit() -> String:
	var git := ProjectSettings.globalize_path("res://").path_join(".git")
	if not FileAccess.file_exists(git.path_join("HEAD")):
		return ""
	var head := FileAccess.get_file_as_string(git.path_join("HEAD")).strip_edges()
	if not head.begins_with("ref: "):
		return head.left(12)
	var ref := head.trim_prefix("ref: ")
	if FileAccess.file_exists(git.path_join(ref)):
		return FileAccess.get_file_as_string(git.path_join(ref)).strip_edges().left(12)
	for line in FileAccess.get_file_as_string(git.path_join("packed-refs")).split("\n"):
		if line.ends_with(" " + ref):
			return line.left(12)
	return ""


func _scene_path() -> String:
	var s := get_tree().current_scene
	return s.scene_file_path if s else ""
