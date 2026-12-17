@tool
class_name UISaveBar
extends HBoxContainer
## Save corner of a tool panel without presets (top right):  [Default] [Revert] [Save●] [Make default●]
## (● = hold to confirm, UIHoldConfirm). Data-agnostic: it never reads or writes; it asks with
## the *_requested signals. Wire it with `SavedSettings.bind(bar)` (docs/arquitetura.md rule 52).
##   Default: the effect's factory values on screen, NOT saved (Revert undoes, Save keeps).
##     Hidden without `has_default` (the file IS the truth: Shadows, Recolor...).
##   Revert: back to the last Save. Disabled without `dirty`.
##   Save: hold 0.6 s. Disabled without `dirty`. A quick tap posts "Hold to save".
##   Make default: hold 1 s; shown with `can_sign` (project only), disabled WITH `dirty`.
## Disabled buttons stay in place (grey), never hide. Feedback: show_result(err, text) = the
## "ok" on the button + the tool snackbar (UISnackbar.post_tool).
## Until someone sets `dirty` (old panels), Save stays enabled and Revert disabled.

signal save_requested
signal revert_requested
signal default_requested
signal sign_requested

## Hold seconds: Save (written for good, but Revert-able until then) and Make default (no way back).
const SAVE_HOLD := 0.6
const SIGN_HOLD := 1.0

const TIP_SAVE := "Hold to save these values for good (the game starts with them)"
const TIP_SAVE_PRESET := "Hold to write the current values over this preset"
const TIP_SAVE_OFF := "Nothing to save"
const TIP_REVERT := "Back to the last saved values"
const TIP_REVERT_OFF := "Nothing changed since the last save"
const TIP_DEFAULT := "Back to this effect's factory values. Not saved: Revert undoes it, Save keeps it"
const TIP_SIGN := "Hold to make the saved values this effect's new factory default"
const TIP_SIGN_OFF := "Save first: the default is made from the saved values"
const TEXT_TAP := "Hold to save"
const TEXT_FAILED := "Save failed"

## Values differ from the last Save.
@export var dirty := false:
	set(value):
		dirty = value
		dirty_known = true
		_sync()
		_sync.call_deferred()  # bind() sets dirty before it connects revert_requested.
## There are factory values (shows Default).
@export var has_default := true:
	set(value):
		has_default = value
		_sync()
## Shows Make default (only from the project; SavedSettings.bind sets it).
@export var can_sign := false:
	set(value):
		can_sign = value
		_sync()
## The Save tooltip while enabled (presets use TIP_SAVE_PRESET).
@export var save_tip := TIP_SAVE:
	set(value):
		save_tip = value
		_sync()

## Someone set `dirty` (a bound bar). False = an old panel: Save stays enabled.
var dirty_known := false
## Another bar that also hears the requests (the UIPresetBar around it), called directly so no
## extra connection shows on these signals: `_on_save_bar(what: StringName)`.
var relay: Object

var default_button: UITextButton
var revert_button: UITextButton
var save_button: UITextButton
var sign_button: UITextButton
var save_hold: UIHoldConfirm
var sign_hold: UIHoldConfirm
## The "✓ Saved" status of a skin's compact corner (null in pixel; see _sync).
var saved_label: Label
## Its row (check icon + the label); shown while there is nothing to save.
var saved_status: HBoxContainer
const TEXT_SAVED := "All saved"


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_THEME_CHANGED:
		_sync()


func _init() -> void:
	add_theme_constant_override(&"separation", UIPalette.SPACE_M)
	default_button = _button("Default")
	default_button.pressed.connect(_request.bind(&"default"))
	revert_button = _button("Revert")
	revert_button.pressed.connect(_request.bind(&"revert"))
	save_button = _button("Save")
	save_hold = _hold(save_button, SAVE_HOLD)
	save_hold.confirmed.connect(_request.bind(&"save"))
	save_hold.tapped.connect(func() -> void: UISnackbar.post_tool(self, TEXT_TAP, UISnackbar.Kind.INFO))
	sign_button = _button("Make default")
	sign_hold = _hold(sign_button, SIGN_HOLD)
	sign_hold.confirmed.connect(_request.bind(&"sign"))
	sign_hold.tapped.connect(func() -> void: UISnackbar.post_tool(self, "Hold to make default", UISnackbar.Kind.INFO))
	_sync()


## The words of each result KIND (SavedSettings passes the kind; the bar owns the text):
## [on OK, on error].
const RESULT_TEXT := {
	&"saved": ["Saved", "Save failed"],
	&"signed": ["Default updated", "Can't update the default"],
	&"sign_dirty": ["", "Save first"],
	&"sign_failed": ["", "Can't update the default"],
}


## After a Save / Make default: OK = the "ok" on the button (it already played on the hold) and
## the snackbar Ok; an error = snackbar Error, no "ok". `what` = a result KIND (RESULT_TEXT), or
## (older panels) the text itself.
func show_result(err: Error, what: Variant = &"saved") -> void:
	UISnackbar.post_tool(self, result_text(err, what), UISnackbar.Kind.OK if err == OK else UISnackbar.Kind.ERROR)


## The sentence for a result: a KIND's words, or a given text (an error on "Saved" = "Save failed").
static func result_text(err: Error, what: Variant) -> String:
	if what is StringName and RESULT_TEXT.has(what):
		var pair: Array = RESULT_TEXT[what]
		return pair[0] if err == OK and pair[0] != "" else pair[1]
	var text := String(what)
	return TEXT_FAILED if err != OK and text == "Saved" else text


func _request(what: StringName) -> void:
	match what:
		&"save":
			save_requested.emit()
		&"revert":
			revert_requested.emit()
		&"default":
			default_requested.emit()
		&"sign":
			sign_requested.emit()
	if relay and is_instance_valid(relay):
		relay.call(&"_on_save_bar", what)


func _sync() -> void:
	if save_button == null:
		return
	default_button.visible = has_default
	default_button.tooltip_text = TIP_DEFAULT
	# A Revert nobody listens to (panel not wired yet) stays off.
	revert_button.disabled = not dirty or not _listens(revert_requested, &"revert")
	revert_button.tooltip_text = TIP_REVERT_OFF if revert_button.disabled else TIP_REVERT
	save_button.disabled = dirty_known and not dirty
	save_button.tooltip_text = TIP_SAVE_OFF if save_button.disabled else save_tip
	sign_button.visible = can_sign
	sign_button.disabled = dirty
	sign_button.tooltip_text = TIP_SIGN_OFF if dirty else TIP_SIGN
	# A skin's compact save corner (theme UISaveBar > hide_clean = 1; rule 79): nothing to save =
	# Revert and Save leave the row and a "✓ Saved" status takes their place (a disabled pill is
	# noise on white paper). The pixel theme has no such constant: grey buttons, as always.
	var compact := is_inside_tree() and has_theme_constant(&"hide_clean", &"UISaveBar") \
			and get_theme_constant(&"hide_clean", &"UISaveBar") == 1
	var clean := compact and dirty_known and not dirty
	revert_button.visible = not clean
	save_button.visible = not clean
	if compact and saved_label == null:
		# A STATUS, not a button: check icon + muted words, no pill (Default next to it is the button).
		saved_status = HBoxContainer.new()
		saved_status.add_theme_constant_override(&"separation", UIPalette.SPACE_S)
		saved_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		saved_status.tooltip_text = TIP_SAVE_OFF
		saved_status.mouse_filter = Control.MOUSE_FILTER_PASS
		var mark := UIIcon.new()
		mark.index = UIIcon.Icon.CHECK
		mark.small = true
		mark.color = UIPalette.SUCCESS_DARK
		saved_status.add_child(mark)
		saved_label = Label.new()
		saved_label.text = TEXT_SAVED
		saved_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		saved_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		saved_label.add_theme_color_override(&"font_color", UIPalette.TEXT_MUTED)
		saved_status.add_child(saved_label)
		add_child(saved_status, false, Node.INTERNAL_MODE_FRONT)
		move_child(saved_status, 0)
	if saved_status:
		saved_status.visible = clean
	if compact:
		save_button.variant = UITextButton.Variant.PRIMARY  # The one action that matters when dirty.


func _listens(sig: Signal, what: StringName) -> bool:
	if not sig.get_connections().is_empty():
		return true
	return relay != null and is_instance_valid(relay) and relay.has_method(&"_relay_listens") \
			and relay.call(&"_relay_listens", what)


func _button(text: String) -> UITextButton:
	var b := UITextButton.new()
	b.text = text
	add_child(b, false, Node.INTERNAL_MODE_FRONT)
	return b


func _hold(b: BaseButton, seconds: float) -> UIHoldConfirm:
	var h := UIHoldConfirm.new()
	h.hold_time = seconds
	h.shape = UIHoldConfirm.Shape.AUTO
	b.add_child(h, false, Node.INTERNAL_MODE_FRONT)
	return h
