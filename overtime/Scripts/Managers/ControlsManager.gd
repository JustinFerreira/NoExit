## No Exit
## Overtime Studios
## Last updated 12/5/26 by Justin Ferreira
## Controls Manager
## - Every control the player can remap, with a keyboard/mouse binding and
##   a controller binding each (Settings > GAME). Changes save to
##   user://controls.cfg and load on start.
## - Gives every action a controller default (the project's input map only
##   has keyboard and mouse), and adds look_left/right/up/down for the right
##   stick.
## - Turns the view from the right stick and the on-screen look stick
##   (TouchControls) through Player.apply_look().
##
## Adding a remappable control: add a line to CONTROLS below.

extends Node

## Emitted when any binding changes (the settings rows refresh from it).
signal bindings_changed

const SAVE_PATH := "user://controls.cfg"

## [action, label shown in Settings]. Order = order in the menu.
const CONTROLS: Array = [
	["forward", "Move Forward"],
	["backward", "Move Back"],
	["left", "Move Left"],
	["right", "Move Right"],
	["look_up", "Look Up"],
	["look_down", "Look Down"],
	["look_left", "Look Left"],
	["look_right", "Look Right"],
	["sprint", "Sprint"],
	["crouch", "Crouch"],
	["lean_left", "Lean Left"],
	["lean_right", "Lean Right"],
	["look_back", "Look Back"],
	["Interact", "Interact"],
	["Keysound", "Use Item"],
	["scrollUp", "Previous Item"],
	["scrollDown", "Next Item"],
	["Inventory", "Inventory"],
	["journal", "Journal"],
	["ui_cancel", "Pause / Back"],
]

## Controller defaults (Xbox layout names; other pads map onto the same buttons).
## Each entry: ["button", JoyButton] or ["axis", JoyAxis, -1 or +1].
const PAD_DEFAULTS := {
	"forward": [["axis", JOY_AXIS_LEFT_Y, -1], ["button", JOY_BUTTON_DPAD_UP]],
	"backward": [["axis", JOY_AXIS_LEFT_Y, 1], ["button", JOY_BUTTON_DPAD_DOWN]],
	"left": [["axis", JOY_AXIS_LEFT_X, -1], ["button", JOY_BUTTON_DPAD_LEFT]],
	"right": [["axis", JOY_AXIS_LEFT_X, 1], ["button", JOY_BUTTON_DPAD_RIGHT]],
	"look_up": [["axis", JOY_AXIS_RIGHT_Y, -1]],
	"look_down": [["axis", JOY_AXIS_RIGHT_Y, 1]],
	"look_left": [["axis", JOY_AXIS_RIGHT_X, -1]],
	"look_right": [["axis", JOY_AXIS_RIGHT_X, 1]],
	"sprint": [["button", JOY_BUTTON_LEFT_STICK]],
	"crouch": [["button", JOY_BUTTON_B]],
	"lean_left": [["button", JOY_BUTTON_LEFT_SHOULDER]],
	"lean_right": [["button", JOY_BUTTON_RIGHT_SHOULDER]],
	"look_back": [["button", JOY_BUTTON_RIGHT_STICK]],
	"Interact": [["button", JOY_BUTTON_A]],
	"Keysound": [["button", JOY_BUTTON_X]],
	"scrollUp": [["axis", JOY_AXIS_TRIGGER_LEFT, 1]],
	"scrollDown": [["axis", JOY_AXIS_TRIGGER_RIGHT, 1]],
	"Inventory": [["button", JOY_BUTTON_BACK]],
	"journal": [["button", JOY_BUTTON_Y]],
	"ui_cancel": [["button", JOY_BUTTON_START]],
}

## Keyboard defaults for the look actions (the arrow keys already move).
const KEY_DEFAULTS := {
	"look_up": [KEY_I],
	"look_down": [KEY_K],
	"look_left": [KEY_U],
	"look_right": [KEY_O],
}

const PAD_BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right",
	JOY_BUTTON_MISC1: "Share", JOY_BUTTON_TOUCHPAD: "Touchpad",
}
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "Left Click", MOUSE_BUTTON_RIGHT: "Right Click",
	MOUSE_BUTTON_MIDDLE: "Middle Click", MOUSE_BUTTON_WHEEL_UP: "Wheel Up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel Down", MOUSE_BUTTON_XBUTTON1: "Mouse 4",
	MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}

## Fastest look speed (radians a second) for the stick settings at 100%.
const MAX_LOOK_SPEED := 6.0
const MIN_LOOK_SPEED := 0.8

## action -> {"kbm": [events], "pad": [events]} as the game started (for Reset).
var _defaults: Dictionary = {}
## Look input from the on-screen stick this frame (-1..1 each way).
var touch_look := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for entry: Variant in CONTROLS:
		var action: String = entry[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
			for key: Variant in KEY_DEFAULTS.get(action, []):
				var ev := InputEventKey.new()
				ev.physical_keycode = key
				InputMap.action_add_event(action, ev)
		if get_events(action, "pad").is_empty():
			for def: Variant in PAD_DEFAULTS.get(action, []):
				InputMap.action_add_event(action, _pad_event(def))
		_defaults[action] = {"kbm": get_events(action, "kbm"), "pad": get_events(action, "pad")}
	_load()


func _process(delta: float) -> void:
	var player: Variant = PlayerManager.player
	if not is_instance_valid(player) or not player.is_inside_tree() or get_tree().paused:
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	var turn := Vector2.ZERO
	if stick != Vector2.ZERO:
		turn += stick * _look_speed("controls/stick_look")
	if touch_look != Vector2.ZERO:
		turn += touch_look * _look_speed("controls/touch_look")
	if turn != Vector2.ZERO and player.has_method("apply_look"):
		# apply_look takes mouse pixels (it multiplies by the mouse sensitivity).
		player.apply_look(turn * delta / maxf(PlayerManager.Sensitivity, 0.0001))


func _look_speed(key: String) -> float:
	var percent: Variant = SettingsManager.get_value(key)
	return lerpf(MIN_LOOK_SPEED, MAX_LOOK_SPEED, float(percent if percent != null else 50) / 100.0)


## ---------------------------------------------------------------------
## Reading and changing bindings
## ---------------------------------------------------------------------

## "kbm" = keyboard and mouse, "pad" = controller.
static func is_pad_event(ev: InputEvent) -> bool:
	return ev is InputEventJoypadButton or ev is InputEventJoypadMotion

func get_events(action: String, device: String) -> Array:
	var out: Array = []
	if not InputMap.has_action(action):
		return out
	for ev in InputMap.action_get_events(action):
		if is_pad_event(ev) == (device == "pad"):
			out.append(ev)
	return out

## What a binding shows in Settings, e.g. "W / Up" or "LS Up / D-Up".
func describe(action: String, device: String) -> String:
	var names: Array = []
	for ev: Variant in get_events(action, device):
		names.append(event_name(ev))
	return " / ".join(names) if not names.is_empty() else "--"

func event_name(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		# The web build can't map physical keys to the layout's keys (it logs an error).
		if ev.physical_keycode != 0 and not OS.has_feature("web"):
			code = DisplayServer.keyboard_get_keycode_from_physical(ev.physical_keycode)
		return OS.get_keycode_string(code)
	if ev is InputEventMouseButton:
		return MOUSE_NAMES.get(ev.button_index, "Mouse %d" % ev.button_index)
	if ev is InputEventJoypadButton:
		return PAD_BUTTON_NAMES.get(ev.button_index, "Button %d" % ev.button_index)
	if ev is InputEventJoypadMotion:
		var up: bool = ev.axis_value < 0
		match ev.axis:
			JOY_AXIS_LEFT_X: return "LS Left" if up else "LS Right"
			JOY_AXIS_LEFT_Y: return "LS Up" if up else "LS Down"
			JOY_AXIS_RIGHT_X: return "RS Left" if up else "RS Right"
			JOY_AXIS_RIGHT_Y: return "RS Up" if up else "RS Down"
			JOY_AXIS_TRIGGER_LEFT: return "LT"
			JOY_AXIS_TRIGGER_RIGHT: return "RT"
		return "Axis %d%s" % [ev.axis, "-" if up else "+"]
	return "?"

## Whether a pressed event can become a binding for this kind of device.
func accepts(ev: InputEvent, device: String) -> bool:
	if device == "pad":
		return (ev is InputEventJoypadButton and ev.pressed) \
			or (ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.6)
	return (ev is InputEventKey and ev.pressed and not ev.echo) \
		or (ev is InputEventMouseButton and ev.pressed)

## Makes `ev` the only keyboard/mouse (or controller) binding for an action.
func rebind(action: String, device: String, ev: InputEvent) -> void:
	for old: Variant in get_events(action, device):
		InputMap.action_erase_event(action, old)
	InputMap.action_add_event(action, _clean_event(ev))
	_save()
	bindings_changed.emit()

func reset_all() -> void:
	for action: Variant in _defaults:
		InputMap.action_erase_events(action)
		for device: Variant in ["kbm", "pad"]:
			for ev: Variant in _defaults[action][device]:
				InputMap.action_add_event(action, ev)
	_save()
	bindings_changed.emit()

## A stored copy of the event with only what matters for matching.
func _clean_event(ev: InputEvent) -> InputEvent:
	if ev is InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		return k
	if ev is InputEventMouseButton:
		var m := InputEventMouseButton.new()
		m.button_index = ev.button_index
		return m
	if ev is InputEventJoypadButton:
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = ev.button_index
		return b
	if ev is InputEventJoypadMotion:
		var a := InputEventJoypadMotion.new()
		a.device = -1
		a.axis = ev.axis
		a.axis_value = 1.0 if ev.axis_value > 0 else -1.0
		return a
	return ev

func _pad_event(def: Array) -> InputEvent:
	if def[0] == "button":
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = def[1]
		return b
	var a := InputEventJoypadMotion.new()
	a.device = -1
	a.axis = def[1]
	a.axis_value = float(def[2])
	return a


## ---------------------------------------------------------------------
## Save / load (only actions that differ from the defaults are written)
## ---------------------------------------------------------------------

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)   # keep other sections (the touch layout)
	for section: Variant in ["kbm", "pad"]:
		if cfg.has_section(section):
			cfg.erase_section(section)
	for action: Variant in _defaults:
		for device: Variant in ["kbm", "pad"]:
			var now := get_events(action, device)
			if not _same(now, _defaults[action][device]):
				cfg.set_value(device, action, now)
	cfg.save(SAVE_PATH)

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for device: Variant in ["kbm", "pad"]:
		if not cfg.has_section(device):
			continue
		for action in cfg.get_section_keys(device):
			if not _defaults.has(action):
				continue
			var events: Variant = cfg.get_value(device, action, [])
			if not events is Array:
				continue
			for old: Variant in get_events(action, device):
				InputMap.action_erase_event(action, old)
			for ev: Variant in events:
				if ev is InputEvent and is_pad_event(ev) == (device == "pad"):
					InputMap.action_add_event(action, ev)

func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not a[i].is_match(b[i], true):
			return false
	return true


## Touch layout storage (used by TouchControls).
func load_touch_layout() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or not cfg.has_section("touch"):
		return {}
	var out := {}
	for id in cfg.get_section_keys("touch"):
		out[id] = cfg.get_value("touch", id)
	return out

func save_touch_layout(layout: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	if cfg.has_section("touch"):
		cfg.erase_section("touch")
	for id: Variant in layout:
		cfg.set_value("touch", id, layout[id])
	cfg.save(SAVE_PATH)
