class_name BugReport
extends RefCounted
## One bug report or idea from Ctrl+B (docs/arquitetura.md, rule 68). Plain data: the reporter
## builds it from the dialog and hands it to the sink (the board's GpcBug or the outbox). Only the
## sink knows the file format.

enum Kind { BUG, IDEA }

## The tags a report may carry (the dialog shows these; any subset, optional).
const TAGS: Array[String] = ["UI", "UX", "Code", "Logic", "Animation", "Shader/VFX", "Art", "Audio",
		"Level", "Performance"]

var kind := Kind.BUG
var title := ""
var text := ""
## Who it goes to ("" = nobody).
var assignee := ""
## Chosen tags (from TAGS).
var tags := PackedStringArray()
## The screenshot with the strokes already applied (the root viewport at the project's base
## resolution), or null: "do not attach".
var image: Image
## The scene file that was running (res://...).
var scene := ""
## Local date and time of the report ("2026-11-15 14:03:12").
var when := ""
## "editor", "debug" (exported debug build) or "release".
var build := ""
## Where and how it happened: commit, version, os, resolution, window, screen, fps, plus what the
## game registered (game_time, player...). Flat, values as text.
var context := {}
## The last lines of the log (oldest first).
var log_lines := PackedStringArray()


## "bug" / "idea" (the word the board uses for the type).
func kind_name() -> String:
	return "idea" if kind == Kind.IDEA else "bug"


## The fields without the image (the outbox JSON).
func to_dict() -> Dictionary:
	return {"kind": kind_name(), "title": title, "text": text, "assignee": assignee,
			"tags": Array(tags), "scene": scene, "when": when, "build": build, "context": context,
			"log": Array(log_lines)}


## The context as "key: value" lines, in a stable order (notes, log files).
func context_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var keys := context.keys()
	keys.sort()
	for k: Variant in keys:
		out.append("%s: %s" % [k, context[k]])
	return out


## A report from what the dialog sends (`submitted(report: Dictionary)`): kind ("bug" / "idea"
## or Kind), title, text, assignee, tags (names from TAGS), image (Image or null). Scene, time and
## build come from here; context and log from the reporter.
static func from_dialog(d: Dictionary, scene_path: String) -> BugReport:
	var r := BugReport.new()
	var k: Variant = d.get("kind", Kind.BUG)
	var is_idea: bool = (k is int and k == Kind.IDEA) or ((k is String or k is StringName) and String(k).to_lower() == "idea")
	r.kind = Kind.IDEA if is_idea else Kind.BUG
	r.title = str(d.get("title", "")).strip_edges()
	r.text = str(d.get("text", "")).strip_edges()
	r.assignee = str(d.get("assignee", "")).strip_edges()
	var t: Variant = d.get("tags", [])
	if t is Array or t is PackedStringArray:
		for tag: Variant in t:
			if String(tag) in TAGS and not String(tag) in r.tags:
				r.tags.append(String(tag))
	var img: Variant = d.get("image")
	r.image = img as Image if img is Image else null
	r.scene = scene_path
	r.when = Time.get_datetime_string_from_system(false, true)
	r.build = current_build()
	return r


static func current_build() -> String:
	if OS.has_feature("editor"):
		return "editor"
	return "debug" if OS.is_debug_build() else "release"
