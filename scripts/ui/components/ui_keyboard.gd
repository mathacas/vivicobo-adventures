@tool
class_name UIKeyboard
extends UIKeyGrid
## The full on-screen keyboard (planos/ui-navegacao.md, 4), layout qwerty_pt in 3 pages:
##   ABC  QWERTY with ç; SHIFT (one tap = the next letter is a capital; two = caps lock; a third
##        turns it off), erase, a wide space, OK.
##   123  digits and symbols  . , ! ? - / @ # * ( ) : ; ' "
##   ÁÃ   the Portuguese accented letters  á à â ã é ê í ó ô õ ú ü ç  (capitals with SHIFT), plus a
##        row of text punctuation  . , ! ? - ' : ; ( )  so every page has 4 rows (same height),
##        and  / @ # *  in the 4 slots next to ú ü ç
## The page keys (123 / ABC / ÁÃ) switch pages; so do L1 / R1 on the gamepad. A physical
## keyboard types as it is (its own Shift). Usually opened by a UITextField
## (`screen_keyboard`), inside a UIModal at the bottom of the screen.

## Shift: off, the next letter only, locked.
enum Shift { OFF, ONCE, LOCK }

const QWERTY_PT := {
	"ABC": [
		"q w e r t y u i o p",
		"a s d f g h j k l ç",
		"{shift}*2 z x c v b n m {bs}",
		"{page:123}*2 {page:ÁÃ}*2 {space}*4 {ok}*2",
	],
	"123": [
		"1 2 3 4 5 6 7 8 9 0",
		". , ! ? - / @ # * (",
		") : ; ' \" {gap}*4 {bs}",
		"{page:ABC}*2 {page:ÁÃ}*2 {space}*4 {ok}*2",
	],
	"ÁÃ": [
		"á à â ã é ê í ó ô õ",
		"{shift}*2 ú ü ç / @ # * {bs}",
		". , ! ? - ' : ; ( )",
		"{page:ABC}*2 {page:123}*2 {space}*4 {ok}*2",
	],
}

var shift := Shift.OFF:
	set(value):
		shift = value
		_relabel()


func _init() -> void:
	super()
	var l := UIKeyLayout.new()
	l.pages = {}
	for page_name: String in QWERTY_PT:
		l.pages[page_name] = PackedStringArray(QWERTY_PT[page_name])
	l.page_order = PackedStringArray(["ABC", "123", "ÁÃ"])
	layout = l


## Shift makes the typed letter a capital; ONCE goes back to OFF after one letter.
func _transform(s: String) -> String:
	if shift == Shift.OFF:
		return s
	var up := s.to_upper()
	if shift == Shift.ONCE and up != s:
		shift = Shift.OFF
	return up


func _key_label(spec: Dictionary) -> String:
	if spec.kind == "char" and shift != Shift.OFF:
		return String(spec.text).to_upper()
	return super(spec)


## Shift shows SHIFT_LOCK while locked.
func _key_icon(spec: Dictionary) -> int:
	if spec.kind == "shift" and shift == Shift.LOCK:
		return UIIcon.Icon.SHIFT_LOCK
	return super(spec)


func _on_shift() -> void:
	shift = [Shift.ONCE, Shift.LOCK, Shift.OFF][shift]


## Labels follow Shift (capitals on the letter keys; the Shift key lit while on).
func _relabel() -> void:
	for k in keys():
		var spec: Dictionary = k.get_meta(&"key")
		if spec.kind == "char" or spec.kind == "shift":
			k.text = _key_label(spec)
		if spec.kind == "shift":
			_set_key_icon(k, spec)
			k.toggle_mode = true
			k.set_pressed_no_signal(shift != Shift.OFF)


func _rebuild() -> void:
	super()
	_relabel()


## Typing text: a physical Space is a space (the gamepad presses keys with A).
func _space_types() -> bool:
	return true
