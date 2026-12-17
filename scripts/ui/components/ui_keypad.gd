@tool
class_name UIKeypad
extends UIKeyGrid
## The small number pad (planos/ui-navegacao.md, 4), a UIKeyGrid with ready layouts by `mode`:
##   PHONE   1 2 3 / 4 5 6 / 7 8 9 / * 0 # / DEL _ OK   (phone numbers, codes)
##   NUMBER  7 8 9 DEL / 4 5 6 / / 1 2 3 , / 0 . OK     (amounts, dates)
##   PIN     1 2 3 / 4 5 6 / 7 8 9 / DEL 0 OK           (digits only, shown as •)
## A physical keyboard types only what the pad's keys type. A custom pad: set `layout` instead.

enum Mode { PHONE, NUMBER, PIN }

const LAYOUTS := {
	Mode.PHONE: ["1 2 3", "4 5 6", "7 8 9", "* 0 #", "{bs} {gap} {ok}"],
	Mode.NUMBER: ["7 8 9 {bs}", "4 5 6 /", "1 2 3 ,", "0 . {ok}*2"],
	Mode.PIN: ["1 2 3", "4 5 6", "7 8 9", "{bs} 0 {ok}"],
}

@export var mode := Mode.PHONE:
	set(value):
		mode = value
		secret = mode == Mode.PIN
		layout = UIKeyLayout.single(PackedStringArray(LAYOUTS[mode]), String(Mode.keys()[mode]))


func _init() -> void:
	super()  # UIKeyGrid builds the display and the rows box.
	mode = mode


func _accepts(ch: String) -> bool:
	return key_for(ch) != null
