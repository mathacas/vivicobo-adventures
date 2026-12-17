@tool
class_name UISettings
extends Resource
## The game's UI defaults that the user picks (gallery: Font + Case + SALVAR), saved as a project
## file (assets/ui/ui_settings.tres) so they are versioned with the game. Editable by hand in
## the Inspector too. The theme fonts follow `font_family` (UIFonts.apply_family / build_theme);
## the case is applied to every Label / Button text by the UITextCase autoload.

enum Case { NORMAL, CAPITALIZED, UPPER, LOWER }
const CASE_NAMES := ["Normal", "Capitalized", "UPPERCASE", "lowercase"]
const PATH := "res://assets/ui/ui_settings.tres"

## Font family of the UI (a key of UIPalette.FAMILIES).
@export var font_family := "Tiny5"
## Font family of the dialogue lines (UIDialogText; UIFonts.Role.DIALOG).
@export var dialog_family := "Fusion Pixel 10"
## Font family of running text: descriptions, missions (UIBody / UIBodyBold; UIFonts.Role.BODY).
@export var body_family := "Fusion Pixel 10"
## How UI text is written: as typed, Each Word Capitalized, UPPER or lower.
@export var text_case := Case.NORMAL
## UI motion speed (rule 53, UIReveal): 1 = normal, 0 = instant (less motion; tests run at 0,
## except the motion check). Not saved by the gallery: a future Settings option.
@export_range(0.0, 2.0, 0.05) var motion_scale := 1.0

static var _current: UISettings


static func current() -> UISettings:
	if _current == null:
		_current = load(PATH) as UISettings if ResourceLoader.exists(PATH) else null
		if _current == null:
			_current = UISettings.new()
	return _current


## `text` written in `which` case (default: the saved one).
static func cased(text: String, which := -1) -> String:
	var c: int = current().text_case if which < 0 else which
	match c:
		Case.UPPER:
			return text.to_upper()
		Case.LOWER:
			return text.to_lower()
		Case.CAPITALIZED:
			var words := text.split(" ")
			for i in words.size():
				var w := words[i]
				if not w.is_empty():
					words[i] = w.substr(0, 1).to_upper() + w.substr(1).to_lower()
			return " ".join(words)
	return text


func save() -> Error:
	return ResourceSaver.save(self, PATH)
