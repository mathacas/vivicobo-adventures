class_name OutboxSink
extends RefCounted
## The default bug report sink (docs/arquitetura.md, rule 68): used when nobody registered one
## (an exported debug build, or a project without a board). One folder per report, made to be
## sent to the team as it is:
##   <dir>/<YYYY-MM-DD_HH-MM-SS>_<title>/report.json   the fields, tags, context and log
##                                     /screenshot.png  the picture with the strokes (if attached)
##                                     /log.txt         the context and the last log lines
## Importing them into a board is the board's job.

const DEFAULT_DIR := "user://bug_reports"
## Longest title part of a folder name.
const SLUG_MAX := 32

var dir := DEFAULT_DIR


func _init(folder := DEFAULT_DIR) -> void:
	dir = folder


## Writes the report. {ok, id, message, folder} (folder = the absolute path, to open it).
func submit(report: BugReport) -> Dictionary:
	var id := folder_name(report)
	var path := dir.path_join(id)
	var n := 2
	while DirAccess.dir_exists_absolute(path):  # Two reports in the same second with the same title.
		path = dir.path_join("%s_%d" % [id, n])
		n += 1
	id = path.get_file()
	var err := DirAccess.make_dir_recursive_absolute(path)
	if err != OK:
		return {"ok": false, "id": "", "folder": "", "message": "Could not create %s (%s)" % [path, error_string(err)]}
	var d := report.to_dict()
	d.id = id
	if report.image:
		err = report.image.save_png(path.path_join("screenshot.png"))
		if err != OK:
			return {"ok": false, "id": id, "folder": "", "message": "Could not save the screenshot (%s)" % error_string(err)}
		d.shot = "screenshot.png"
	var f := FileAccess.open(path.path_join("report.json"), FileAccess.WRITE)
	if f == null:
		return {"ok": false, "id": id, "folder": "", "message": "Could not write the report (%s)" % error_string(FileAccess.get_open_error())}
	f.store_string(JSON.stringify(d, "\t") + "\n")
	f.close()
	var log_file := FileAccess.open(path.path_join("log.txt"), FileAccess.WRITE)
	if log_file:
		log_file.store_string("\n".join(report.context_lines()) + "\n\n" + "\n".join(report.log_lines) + "\n")
		log_file.close()
	var folder := ProjectSettings.globalize_path(path)
	return {"ok": true, "id": id, "folder": folder, "message": "Saved in %s" % folder}


## Nobody to assign in the outbox (the field hides).
func people() -> PackedStringArray:
	return PackedStringArray()


## "<YYYY-MM-DD_HH-MM-SS>_<title in lowercase letters and digits>" (from the report's time).
static func folder_name(report: BugReport) -> String:
	var stamp := report.when.replace(" ", "_").replace(":", "-")
	if stamp == "":
		stamp = Time.get_datetime_string_from_system(false, true).replace(" ", "_").replace(":", "-")
	var slug := ""
	var gap := false
	for c in report.title.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			if gap and slug != "":
				slug += "_"
			slug += c
			gap = false
		else:
			gap = true
	slug = slug.left(SLUG_MAX).trim_suffix("_")
	return stamp + ("_" + slug if slug != "" else "")
