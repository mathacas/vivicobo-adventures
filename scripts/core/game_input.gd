class_name GameInput
extends RefCounted
## Input actions, registered in code (keyboard + gamepad) so project.godot stays readable.
## Call GameInput.ensure() once (level ready); it is idempotent.

const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"
const MOVE_FORWARD := &"move_forward"
const MOVE_BACK := &"move_back"
const MOP := &"mop"                  ## hold = mop (spends water)
const ZOOM_IN := &"zoom_in"
const ZOOM_OUT := &"zoom_out"
const RESET := &"reset_floor"        ## reload the room (all dirty again)
const SKIN_NEXT := &"skin_next"      ## cycle the robot color skins
const SKIN_PREV := &"skin_prev"      ## previous skin (no binding for now: L3 only cycles forward)
const RADIO_NEXT := &"radio_next"    ## next music station (d-pad right, V)
const RADIO_PREV := &"radio_prev"    ## previous music station (d-pad left, C)
const SCAN := &"scan"                ## robot scanner pulse
const RUN := &"run"                  ## hold: robot runs (faster, still vacuums)
const SONAR := &"sonar"              ## sonar pulse: dirt around lights up yellow for a while
const TOOL_WHEEL := &"tool_wheel"  ## hold: product wheel (L1); the left stick picks, release chooses
const NEXT_LEVEL := &"next_level"  ## dev shortcut (L): next level in Levels.LIST
const PAUSE := &"pause"            ## open / close the pause menu (Esc, Start)
const MENU_UP := &"menu_up"        ## menu navigation (PauseMenu)
const MENU_DOWN := &"menu_down"
const MENU_ACCEPT := &"menu_accept"
const MENU_BACK := &"menu_back"


static func ensure() -> void:
	_add(MOVE_LEFT, [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_add(MOVE_RIGHT, [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_add(MOVE_FORWARD, [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add(MOVE_BACK, [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add(MOP, [KEY_SPACE], [JOY_BUTTON_B], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])  # use item: circle and R2 (human, for now)
	_add(ZOOM_IN, [KEY_E, KEY_EQUAL], [], [[JOY_AXIS_RIGHT_Y, -1.0]])  # right stick up/down only (human); d-pad is free
	_add(ZOOM_OUT, [KEY_Q, KEY_MINUS], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_add(RESET, [KEY_R], [JOY_BUTTON_BACK], [])
	_add(SKIN_NEXT, [], [JOY_BUTTON_LEFT_STICK], [])  # L3 click only (human: the d-pad is the radio now)
	_add(SKIN_PREV, [], [], [])  # kept registered (Robot reads it), no binding
	_add(RADIO_NEXT, [KEY_V], [JOY_BUTTON_DPAD_RIGHT], [])  # d-pad right (human)
	_add(RADIO_PREV, [KEY_C], [JOY_BUTTON_DPAD_LEFT], [])  # d-pad left (human)
	_add(SCAN, [KEY_F], [JOY_BUTTON_Y], [])  # triangle (human); L1 = radial menu, d-pad up = sonar (later)
	_add(RUN, [KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER], [])  # R1 (human)
	_add(SONAR, [KEY_G], [JOY_BUTTON_DPAD_UP], [])  # d-pad up (human)
	_add(TOOL_WHEEL, [KEY_TAB], [JOY_BUTTON_LEFT_SHOULDER], [])  # L1 (human): the robot stops, the left stick picks; keys 1-4 pick directly
	_add(NEXT_LEVEL, [KEY_L], [], [])  # dev shortcut: next level (the pause menu picks one)
	_add(PAUSE, [KEY_ESCAPE], [JOY_BUTTON_START], [])
	_add(MENU_UP, [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add(MENU_DOWN, [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	for a: StringName in [MENU_UP, MENU_DOWN]:
		InputMap.action_set_deadzone(a, 0.5)  # a resting or drifting stick never scrolls the menu
	_add(MENU_ACCEPT, [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE], [JOY_BUTTON_A], [])
	_add(MENU_BACK, [KEY_BACKSPACE], [JOY_BUTTON_B], [])


static func _add(action: StringName, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for k: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b: JoyButton in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for a: Array in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
