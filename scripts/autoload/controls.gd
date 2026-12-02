extends Node
## Sets up every input action in code: keyboard + mouse and an Xbox-style gamepad.
## (The 2019 demo used a custom twin-stick controller; this replaces it.)
##
## Keeping the bindings here instead of in project.godot makes them easy to read,
## change, and later expose in a rebinding menu.

signal device_changed(is_gamepad: bool)

const STICK_DEADZONE := 0.2

var using_gamepad := false

# action -> list of bindings. Binding formats:
#   "key:W"                 physical keyboard key (layout independent)
#   "mouse:1"               mouse button index (1 left, 2 right)
#   "joy:A"                 gamepad button (Xbox names)
#   "axis:LEFT_Y:-"         gamepad axis + direction
const BINDINGS := {
	# --- walking (also used to steer the boat and swing the winch)
	"move_forward": ["key:W", "key:UP", "axis:LEFT_Y:-"],
	"move_back": ["key:S", "key:DOWN", "axis:LEFT_Y:+"],
	"move_left": ["key:A", "key:LEFT", "axis:LEFT_X:-"],
	"move_right": ["key:D", "key:RIGHT", "axis:LEFT_X:+"],
	"look_left": ["axis:RIGHT_X:-"],
	"look_right": ["axis:RIGHT_X:+"],
	"look_up": ["axis:RIGHT_Y:-"],
	"look_down": ["axis:RIGHT_Y:+"],
	"jump": ["key:SPACE", "joy:A"],
	"sprint": ["key:SHIFT", "joy:LEFT_STICK"],
	# --- actions
	"interact": ["key:E", "joy:Y"],           # board/leave boat, use winch, open chest
	"exit_vehicle": ["key:Q", "joy:B"],       # leave boat/winch (as in the original)
	"grab": ["key:F", "mouse:1", "joy:X"],    # pick up / drop, winch hook grab / release
	"throw": ["key:G", "mouse:2", "joy:RIGHT_SHOULDER"],
	# --- boat: triggers work as throttle in addition to W/S and the left stick
	"throttle": ["key:W", "key:UP", "axis:TRIGGER_RIGHT:+", "axis:LEFT_Y:-"],
	"reverse": ["key:S", "key:DOWN", "axis:TRIGGER_LEFT:+", "axis:LEFT_Y:+"],
	"camera_toggle": ["key:C", "joy:BACK"],
	# --- winch hook up / down (triggers or W/S)
	"hook_up": ["key:W", "key:UP", "axis:TRIGGER_RIGHT:+", "axis:LEFT_Y:-"],
	"hook_down": ["key:S", "key:DOWN", "axis:TRIGGER_LEFT:+", "axis:LEFT_Y:+"],
	# --- menus
	"pause": ["key:ESCAPE", "joy:START"],
	"show_controls": ["key:F1"],
}

const KEYS := {
	"W": KEY_W, "A": KEY_A, "S": KEY_S, "D": KEY_D, "E": KEY_E, "Q": KEY_Q, "F": KEY_F,
	"G": KEY_G, "C": KEY_C, "H": KEY_H, "F1": KEY_F1,
	"UP": KEY_UP, "DOWN": KEY_DOWN, "LEFT": KEY_LEFT, "RIGHT": KEY_RIGHT,
	"SPACE": KEY_SPACE, "SHIFT": KEY_SHIFT, "ESCAPE": KEY_ESCAPE,
}
const JOY_BUTTONS := {
	"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "X": JOY_BUTTON_X, "Y": JOY_BUTTON_Y,
	"BACK": JOY_BUTTON_BACK, "START": JOY_BUTTON_START,
	"LEFT_STICK": JOY_BUTTON_LEFT_STICK, "RIGHT_STICK": JOY_BUTTON_RIGHT_STICK,
	"LEFT_SHOULDER": JOY_BUTTON_LEFT_SHOULDER, "RIGHT_SHOULDER": JOY_BUTTON_RIGHT_SHOULDER,
}
const JOY_AXES := {
	"LEFT_X": JOY_AXIS_LEFT_X, "LEFT_Y": JOY_AXIS_LEFT_Y,
	"RIGHT_X": JOY_AXIS_RIGHT_X, "RIGHT_Y": JOY_AXIS_RIGHT_Y,
	"TRIGGER_LEFT": JOY_AXIS_TRIGGER_LEFT, "TRIGGER_RIGHT": JOY_AXIS_TRIGGER_RIGHT,
}

# Human readable labels for prompts, per device.
const LABELS := {
	"interact": ["E", "Y"],
	"exit_vehicle": ["Q", "B"],
	"grab": ["F / LMB", "X"],
	"throw": ["G / RMB", "RB"],
	"jump": ["Space", "A"],
	"sprint": ["Shift", "L3"],
	"camera_toggle": ["C", "View"],
	"pause": ["Esc", "Menu"],
	"move": ["WASD", "Left stick"],
	"look": ["Mouse", "Right stick"],
	"throttle": ["W / S", "RT / LT"],
	"steer": ["A / D", "Left stick"],
	"swing": ["A / D", "Left stick"],
	"hook": ["W / S", "RT / LT"],
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action in BINDINGS:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, STICK_DEADZONE)
		for b in BINDINGS[action]:
			var ev := _make_event(b)
			if ev:
				InputMap.action_add_event(action, ev)


func _make_event(spec: String) -> InputEvent:
	var parts := spec.split(":")
	match parts[0]:
		"key":
			if not KEYS.has(parts[1]):
				push_warning("Unknown key " + parts[1])
				return null
			var ev := InputEventKey.new()
			ev.physical_keycode = KEYS[parts[1]]
			return ev
		"mouse":
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT if parts[1] == "1" else MOUSE_BUTTON_RIGHT
			return mb
		"joy":
			var jb := InputEventJoypadButton.new()
			jb.button_index = JOY_BUTTONS[parts[1]]
			return jb
		"axis":
			var jm := InputEventJoypadMotion.new()
			jm.axis = JOY_AXES[parts[1]]
			jm.axis_value = -1.0 if parts[2] == "-" else 1.0
			return jm
	push_warning("Unknown binding " + spec)
	return null


func _input(event: InputEvent) -> void:
	var pad := using_gamepad
	if event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	elif event is InputEventMouseMotion and event.relative.length() > 4.0:
		pad = false
	if pad != using_gamepad:
		using_gamepad = pad
		device_changed.emit(pad)


## Label for an action on the device the player is currently using, e.g. "[E]" or "(Y)".
func label(action: String) -> String:
	if not LABELS.has(action):
		return action
	var l: String = LABELS[action][1 if using_gamepad else 0]
	return "(" + l + ")" if using_gamepad else "[" + l + "]"
