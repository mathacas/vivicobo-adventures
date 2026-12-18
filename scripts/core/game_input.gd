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
const CAM_LEFT := &"cam_left"    ## turn the camera one 90° step (Q; right stick flicked left)
const CAM_RIGHT := &"cam_right"  ## (E; right stick flicked right)
## Control experiment (human, to try): the right stick (Q/E) turns the ROBOT; holding PRECISAO (L2 / Ctrl) makes
## it the camera (left/right 90° steps, up/down zoom). false = back to the right stick always being the camera.
const RIGHT_STICK_TURNS_ROBOT := true
const RESET := &"reset_floor"        ## reload the room (all dirty again)
const CONTRACT := &"contract"        ## show / hide the active contract card over the game (L3, K)
const SKIN_PREV := &"skin_prev"      ## previous skin (no binding for now: L3 only cycles forward)
const HAT_NEXT := &"hat_next"        ## debug: cycle the robot hats (H; RobotModel.next_accessory)
const FLASHLIGHT := &"flashlight"    ## toggle the robot's flashlight (R3, B; RobotModel.lights, free for now)
const ANTENNA_NEXT := &"antenna_next"  ## debug: cycle the robot antennas (N)
const RADIO_NEXT := &"radio_next"    ## next music station (d-pad right, V)
const RADIO_PREV := &"radio_prev"    ## previous music station (d-pad left, C)
const SCAN := &"scan"                ## robot scanner pulse
const RUN := &"run"                  ## hold: robot runs (faster, still vacuums)
const PRECISAO := &"precisao"        ## hold: "modo precisão" (human), slow gear for precise driving (L2, analog; Ctrl)
const SCRUB := &"scrub"              ## hold: side brushes out, scrub hard in front (square, X)
const ACTION := &"action"            ## interact (cross, J); nothing to interact with: a cute hop (Robot.hop)
const SONAR := &"sonar"              ## sonar pulse: dirt around lights up yellow for a while
const TOOL_WHEEL := &"tool_wheel"  ## hold: product wheel (L1); the left stick picks, release chooses
const NEXT_LEVEL := &"next_level"  ## dev shortcut (L): next level in Levels.LIST
const PAUSE := &"pause"            ## open / close the pause menu (Esc, Start)
const MENU_UP := &"menu_up"        ## menu navigation (PauseMenu)
const MENU_DOWN := &"menu_down"
const CUSTOMIZE := &"customize"      ## at the base: the robot customization screen (T / triangle-Y)
const TAB_PREV := &"tab_prev"        ## customization screen: previous tab (Q / L1)
const CUSTOM_RESET := &"custom_reset"  ## customization edit mode: reset the accessory transform (R / square)
const TAB_NEXT := &"tab_next"        ## next tab (E / R1)
const LOOK_RESET := &"look_reset"  ## customization screen: HOLD (X key; L3 + R3 on the pad, polled) clears the whole look
const ROOMS := &"rooms"              ## peek at the all-rooms overview for a few seconds (d-pad down; the keyboard key is undecided: Down = reverse)
const MENU_LEFT := &"menu_left"
const MENU_RIGHT := &"menu_right"
const MENU_ACCEPT := &"menu_accept"
const MENU_BACK := &"menu_back"


static func ensure() -> void:
	_add(MOVE_LEFT, [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_add(MOVE_RIGHT, [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_add(MOVE_FORWARD, [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add(MOVE_BACK, [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add(MOP, [KEY_SPACE], [JOY_BUTTON_B], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])  # use item: circle and R2 (human, for now)
	_add(ZOOM_IN, [KEY_EQUAL, KEY_KP_ADD], [], [[JOY_AXIS_RIGHT_Y, -1.0]])  # right stick up/down (human); keyboard: mouse wheel, + and -
	_add(ZOOM_OUT, [KEY_MINUS, KEY_KP_SUBTRACT], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_add(CAM_LEFT, [KEY_Q], [], [[JOY_AXIS_RIGHT_X, -1.0]])  # Q/E were zoom: the camera turns in 90° steps now (human)
	_add(CAM_RIGHT, [KEY_E], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_add(RESET, [KEY_R], [JOY_BUTTON_BACK], [])
	_add(CONTRACT, [KEY_K], [JOY_BUTTON_LEFT_STICK], [])  # L3 (human); skins change only at the base (Customizar)
	_add(SKIN_PREV, [], [], [])  # kept registered (Robot reads it), no binding
	_add(HAT_NEXT, [KEY_H], [], [])  # debug, keyboard only (R3 is the flashlight now)
	_add(FLASHLIGHT, [KEY_B], [JOY_BUTTON_RIGHT_STICK], [])  # R3 (human); T is Customizar, B was free
	_add(ANTENNA_NEXT, [KEY_N], [], [])
	_add(RADIO_NEXT, [KEY_V], [JOY_BUTTON_DPAD_RIGHT], [])  # d-pad right (human)
	_add(RADIO_PREV, [KEY_C], [JOY_BUTTON_DPAD_LEFT], [])  # d-pad left (human)
	_add(SCAN, [KEY_F], [JOY_BUTTON_Y], [])  # triangle (human); L1 = radial menu, d-pad up = sonar (later)
	_add(RUN, [KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER], [])  # R1 (human)
	_add(PRECISAO, [KEY_CTRL], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])  # L2 (human): analog, how slow follows the trigger
	_add(SCRUB, [KEY_X], [JOY_BUTTON_X], [])  # square (human: it was free)
	_add(ACTION, [KEY_J], [JOY_BUTTON_A], [])  # cross (human); C is the radio on the keyboard
	_add(SONAR, [KEY_G], [JOY_BUTTON_DPAD_UP], [])  # d-pad up (human)
	_add(TOOL_WHEEL, [KEY_TAB], [JOY_BUTTON_LEFT_SHOULDER], [])  # L1 (human): the robot stops, the left stick picks; keys 1-4 pick directly
	_add(NEXT_LEVEL, [KEY_L], [], [])  # dev shortcut: next level (the pause menu picks one)
	_add(PAUSE, [KEY_ESCAPE], [JOY_BUTTON_START], [])
	_add(MENU_UP, [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add(MENU_DOWN, [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	for a: StringName in [MENU_UP, MENU_DOWN]:
		InputMap.action_set_deadzone(a, 0.5)  # a resting or drifting stick never scrolls the menu
	_add(CUSTOMIZE, [KEY_T], [JOY_BUTTON_Y], [])
	_add(TAB_PREV, [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], [])
	_add(CUSTOM_RESET, [KEY_R], [JOY_BUTTON_X], [])
	_add(TAB_NEXT, [KEY_E], [JOY_BUTTON_RIGHT_SHOULDER], [])
	_add(LOOK_RESET, [KEY_X], [], [])
	_add(ROOMS, [], [JOY_BUTTON_DPAD_DOWN], [])
	_add(MENU_LEFT, [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add(MENU_RIGHT, [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	for a: StringName in [MENU_LEFT, MENU_RIGHT]:
		InputMap.action_set_deadzone(a, 0.5)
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


## True when the right stick (and Q/E) drive the camera right now: always, unless the
## RIGHT_STICK_TURNS_ROBOT experiment is on, where PRECISAO (L2 / Ctrl) must be held.
static func right_stick_is_camera() -> bool:
	if not RIGHT_STICK_TURNS_ROBOT:
		return true
	return InputMap.has_action(PRECISAO) and Input.get_action_raw_strength(PRECISAO) > 0.3
