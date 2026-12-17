class_name BugLogTail
extends Logger
## The last lines of the engine's log (prints, warnings, errors), kept in memory for the bug report
## (rule 68). Added with OS.add_logger by the BugReporter (debug builds only). The engine may call
## it from any thread: a Mutex guards the ring.

## Lines kept.
const SIZE := 50

var _lines := PackedStringArray()
var _mutex := Mutex.new()


func _log_message(message: String, error: bool) -> void:
	for line in message.strip_edges(false, true).split("\n"):
		_push(("ERR " if error else "") + line)


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
	var what := rationale if rationale != "" else code
	var kind := "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
	_push("%s: %s (%s:%d %s)" % [kind, what, file.get_file(), line, function])


## A copy of the kept lines, oldest first.
func lines() -> PackedStringArray:
	_mutex.lock()
	var out := _lines.duplicate()
	_mutex.unlock()
	return out


func _push(line: String) -> void:
	_mutex.lock()
	_lines.append(line)
	if _lines.size() > SIZE:
		_lines = _lines.slice(_lines.size() - SIZE)
	_mutex.unlock()
