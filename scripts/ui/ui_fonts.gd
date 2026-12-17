@tool
class_name UIFonts
extends RefCounted
## Fonts of the UI, aligned by their DRAWN capitals (see UIPalette.FONTS).
## variation(name) = the font with its line box trimmed to exactly its capitals: centering a box,
## an icon or a switch on a text row then centers it on the letters, for any font.

static var _cache := {}


static func spec(font_name: String) -> Array:
	return UIPalette.FONTS.get(font_name, UIPalette.FONTS[UIPalette.TEXT_FONT])


static func size_of(font_name: String) -> int:
	return spec(font_name)[1]


## The font trimmed to its capitals (cached).
static func variation(font_name: String) -> FontVariation:
	if _cache.has(font_name):
		return _cache[font_name]
	var s := spec(font_name)
	var v := FontVariation.new()
	v.base_font = s[0] if s[0] is Font else load(s[0])  # A skin row may hold the Font (rule 79).
	if s.size() > 7 and int(s[7]) > 0:  # Weight axis (Tiny5 Bold).
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): int(s[7])}
	v.spacing_top = -int(s[2])  # Empty rows above the capitals.
	v.spacing_bottom = -(int(s[4]) - int(s[2]) - int(s[3]))  # Rows below them (descent).
	_cache[font_name] = v
	return v


## Switches a theme's text font (live: every control using the theme updates).
static func apply(theme: Theme, font_name: String) -> void:
	theme.default_font = variation(font_name)
	theme.default_font_size = size_of(font_name)
	theme.set_constant(&"line_spacing", &"Label", line_gap(font_name))


## Space between two lines of text (capitals box to capitals box) so accents and descenders
## never touch the next line: ink below the capitals + PAD_S free + ink of accents above.
static func line_gap(font_name: String) -> int:
	var s := spec(font_name)
	return int(s[6]) + UIPalette.PAD_S + int(s[5])


## Gap between two stacked labels of DIFFERENT fonts (e.g. a UI name over a dialogue line): the ink
## below the upper one + PAD_S + the ink of accents above the lower one.
static func stack_gap(upper_font: String, lower_font: String) -> int:
	return int(spec(upper_font)[6]) + UIPalette.PAD_S + int(spec(lower_font)[5])


## The labels font of a role's saved family (UISettings).
static func role_label_font(role: Role) -> String:
	return family(role_family(role))[1]


## [controls/titles font, labels font] of a family (UIPalette.FAMILIES).
static func family(name: String) -> Array:
	return UIPalette.FAMILIES.get(name, [UIPalette.TEXT_FONT, UIPalette.LABEL_FONT])


## Controls/titles font name of the saved family (UISettings).
static func text_font_name() -> String:
	return family(UISettings.current().font_family)[0]


static func label_font_name() -> String:
	return family(UISettings.current().font_family)[1]


## The 3 font ROLES (planos/fontes-densidade.md): each one picks a family on its own.
##   UI = menus, HUD, buttons, labels, captions, tabs, tooltips;
##   DIALOG = the lines of the dialogue box (UIDialogText);
##   BODY = running text: item descriptions, missions, confirmations (UIBody / UIBodyBold).
enum Role { UI, DIALOG, BODY }
const ROLE_NAMES := ["UI", "Diálogo", "Texto corrido"]
## The theme types each role drives: [type, 0 = the family's controls font / 1 = its labels font].
const ROLE_TYPES := {
	Role.UI: [[&"UITitle", 0], [&"Label", 1], [&"UIFieldSmall", 1], [&"UICaption", 1],
			[&"UITabLabel", 1], [&"UITooltipLabel", 1]],
	Role.DIALOG: [[&"UIDialogText", 1]],
	Role.BODY: [[&"UIBody", 1], [&"UIBodyBold", 0]],
}
## The font FILES each role saves into (SALVAR): [path, 0 / 1 as above]. Scenes outside the theme
## (the dialogue box) can load these files directly.
const ROLE_FILES := {
	Role.UI: [["res://assets/ui/ui_font.tres", 0], ["res://assets/ui/ui_font_label.tres", 1]],
	Role.DIALOG: [["res://assets/ui/ui_font_dialog.tres", 1]],
	Role.BODY: [["res://assets/ui/ui_font_body.tres", 1], ["res://assets/ui/ui_font_body_bold.tres", 0]],
}
## Text types with several lines: their line spacing follows the font.
const MULTILINE := [&"Label", &"UIBody", &"UIBodyBold", &"UIDialogText"]


## The saved family of a role (UISettings).
static func role_family(role: Role) -> String:
	var s := UISettings.current()
	match role:
		Role.DIALOG:
			return s.dialog_family
		Role.BODY:
			return s.body_family
	return s.font_family


## Switches one role live in `theme` (Design System picker): fonts, sizes and line spacing.
static func apply_role(theme: Theme, role: Role, family_name: String) -> void:
	var f := family(family_name)
	if role == Role.UI:
		apply(theme, f[0])
	for spec: Array in ROLE_TYPES[role]:
		var font_name: String = f[spec[1]]
		theme.set_font(&"font", spec[0], variation(font_name))
		theme.set_font_size(&"font_size", spec[0], size_of(font_name))
		if spec[0] in MULTILINE:
			theme.set_constant(&"line_spacing", spec[0], line_gap(font_name))


## Old name (UI role only).
static func apply_family(theme: Theme, family_name: String) -> void:
	apply_role(theme, Role.UI, family_name)


## Makes the 3 roles the game default: rewrites the font FILES IN PLACE (ROLE_FILES), points the
## theme at them with the sizes and line spacing, and saves the theme + UISettings.
## `families` = one family per Role. Returns OK or the first error.
static func save_roles_as_default(families: Array, text_case: int) -> Error:
	var theme := load("res://assets/ui/ui_theme.tres") as Theme
	for role: int in ROLE_FILES:
		var f := family(families[role])
		for spec: Array in ROLE_FILES[role]:
			var path: String = spec[0]
			var src := variation(f[spec[1]])
			var res := (load(path) as FontVariation) if ResourceLoader.exists(path) else FontVariation.new()
			res.base_font = src.base_font
			res.variation_opentype = src.variation_opentype
			res.spacing_top = src.spacing_top
			res.spacing_bottom = src.spacing_bottom
			var err := ResourceSaver.save(res, path)
			if err != OK:
				return err
		# The theme must point at the font FILES (not at live variations) before saving.
		for spec: Array in ROLE_TYPES[role]:
			var font_name: String = f[spec[1]]
			if theme.get_type_variation_base(spec[0]).is_empty() and not ClassDB.class_exists(spec[0]):
				theme.set_type_variation(spec[0], &"Label")
			theme.set_font(&"font", spec[0], load(_role_file(role, spec[1])))
			theme.set_font_size(&"font_size", spec[0], size_of(font_name))
			if spec[0] in MULTILINE:
				theme.set_constant(&"line_spacing", spec[0], line_gap(font_name))
		if role == Role.UI:
			theme.default_font = load(ROLE_FILES[role][0][0])
			theme.default_font_size = size_of(f[0])
	var uids := read_uids(theme.resource_path)
	var err2 := ResourceSaver.save(theme, theme.resource_path)
	restore_uids(theme.resource_path, uids)
	if err2 != OK:
		return err2
	var s := UISettings.current()
	s.font_family = families[Role.UI]
	s.dialog_family = families[Role.DIALOG]
	s.body_family = families[Role.BODY]
	s.text_case = text_case
	return s.save()


## The file of a role that holds its controls (0) or labels (1) font; a role with one file uses it.
static func _role_file(role: Role, which: int) -> String:
	for spec: Array in ROLE_FILES[role]:
		if spec[1] == which:
			return spec[0]
	return ROLE_FILES[role][0][0]


## Old entry point: only the UI role changes; dialogue and running text keep their saved family.
static func save_family_as_default(family_name: String, text_case: int) -> Error:
	return save_roles_as_default([family_name, role_family(Role.DIALOG), role_family(Role.BODY)], text_case)


## Saving outside the editor writes the file WITHOUT its uids (the editor gave them; scenes point
## at the theme by uid). Read them before the save...
static func read_uids(path: String) -> Dictionary:
	var uids := {}
	if not FileAccess.file_exists(path):
		return uids
	var re := RegEx.create_from_string("^\\[(gd_resource|ext_resource) .*uid=\"(uid://[a-z0-9]+)\"")
	var path_re := RegEx.create_from_string(" path=\"([^\"]+)\"")
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if not line.begins_with("["):
			continue
		var m := re.search(line)
		if m == null:
			continue
		var p := path_re.search(line)
		uids["" if m.get_string(1) == "gd_resource" else p.get_string(1)] = m.get_string(2)
	return uids


## ...and put them back after it (same resources, same uids: nothing is invented).
static func restore_uids(path: String, uids: Dictionary) -> void:
	if uids.is_empty():
		return
	var path_re := RegEx.create_from_string(" path=\"([^\"]+)\"")
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for i in lines.size():
		var line := lines[i]
		if " uid=\"" in line:
			continue
		if line.begins_with("[gd_resource ") and uids.has(""):
			lines[i] = line.trim_suffix("]") + " uid=\"%s\"]" % uids[""]
		elif line.begins_with("[ext_resource "):
			var p := path_re.search(line)
			if p and uids.has(p.get_string(1)):
				lines[i] = line.replace(" path=\"", " uid=\"%s\" path=\"" % uids[p.get_string(1)])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(lines))


