@tool
class_name UIVariant
extends Resource
## A color variant of a UI building block (Header, Banner, Panel, Button, Tag): background,
## text and border colors (+ case and weight). Saved as assets/ui/variants/<type>_<name>.tres,
## made in the UI Workshop (scenes/test/ui_workshop.tscn) or by hand in the Inspector.
## Use it with UIVariantPanel / UIVariantButton (an @export var variant: UIVariant), or anywhere
## with UIVariantStyleBox. The gallery lists every saved variant automatically.

enum Kind { HEADER, BANNER, PANEL, BUTTON, TAG }
const KIND_NAMES := ["Header", "Banner", "Panel", "Button", "Tag"]
const DIR := "res://assets/ui/variants"

@export var kind := Kind.HEADER:
	set(value):
		kind = value
		emit_changed()
## Name shown in lists (also the file name).
@export var variant_name := "nova":
	set(value):
		variant_name = value
		emit_changed()
@export var bg := Color("f9c22b"):
	set(value):
		bg = value
		emit_changed()
@export var text := Color("6e2727"):
	set(value):
		text = value
		emit_changed()
@export var border := Color("2e222f"):
	set(value):
		border = value
		emit_changed()
## Light line on top (Header, Banner, Button, Tag). Transparent (alpha 0) = automatic: the
## background 1 step lighter in its Paleta Vivi ramp (UIPalette.ramp_step).
@export var highlight := Color(0, 0, 0, 0):
	set(value):
		highlight = value
		emit_changed()
## Darker "lip" at the bottom (shadow). Transparent (alpha 0) = automatic: the background
## 1 step darker in its Paleta Vivi ramp (UIPalette.ramp_step).
@export var shadow := Color(0, 0, 0, 0):
	set(value):
		shadow = value
		emit_changed()
## Text case: -1 = the game default (UISettings); else UISettings.Case.
@export_enum("Game default:-1", "Normal:0", "Capitalized:1", "UPPERCASE:2", "lowercase:3") var text_case := -1:
	set(value):
		text_case = value
		emit_changed()
## Text in the bold (title) font; off = the label font.
@export var bold := true:
	set(value):
		bold = value
		emit_changed()


## The highlight / shadow actually drawn (automatic ones come from `base`, default `bg`).
func highlight_color(base := Color(0, 0, 0, 0)) -> Color:
	return highlight if highlight.a > 0.0 else UIPalette.ramp_step(bg if base.a <= 0.0 else base, UIPalette.STEP_HIGHLIGHT)


func shadow_color(base := Color(0, 0, 0, 0)) -> Color:
	return shadow if shadow.a > 0.0 else UIPalette.ramp_step(bg if base.a <= 0.0 else base, UIPalette.STEP_SHADOW)


func kind_name() -> String:
	return KIND_NAMES[kind]


func file_path() -> String:
	return "%s/%s_%s.tres" % [DIR, kind_name().to_lower(), variant_name.to_snake_case().validate_filename()]


func cased(s: String) -> String:
	return UISettings.cased(s, text_case) if text_case >= 0 else UISettings.cased(s)


func save_to_project() -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	return ResourceSaver.save(self, file_path())


## Every saved variant, by type then name.
static func load_all() -> Array[UIVariant]:
	var out: Array[UIVariant] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".tres") or f.ends_with(".tres.remap"):
			var v := load("%s/%s" % [DIR, f.trim_suffix(".remap")]) as UIVariant
			if v:
				out.append(v)
	out.sort_custom(func(a: UIVariant, b: UIVariant) -> bool:
		return a.kind < b.kind if a.kind != b.kind else a.variant_name < b.variant_name)
	return out


## A ready control showing `v` (for galleries / lists): a button or a panel with its name.
static func make_preview(v: UIVariant, label := "") -> Control:
	var shown := label if label != "" else v.variant_name.capitalize()
	if v.kind == Kind.BUTTON:
		var b := Button.new()
		b.set_script(load("res://scripts/ui/components/ui_variant_button.gd"))
		b.set("variant", v)
		b.text = shown
		b.tooltip_text = "%s · %s" % [v.kind_name(), v.variant_name]
		return b
	var p := PanelContainer.new()
	p.set_script(load("res://scripts/ui/components/ui_variant_panel.gd"))
	p.set("variant", v)
	p.set("text", shown)
	p.tooltip_text = "%s · %s" % [v.kind_name(), v.variant_name]
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p
