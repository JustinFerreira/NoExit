## No Exit
## Overtime Studios
## Last updated 12/8/26 by Justin Ferreira
## Touch Controls (autoload)
## - On-screen controls for phones and tablets: a move stick that appears
##   wherever the left thumb lands (push it to the edge to run), lean
##   buttons beside it, a look stick on the right (tap it to interact) with a
##   Use button (F) next to it, two buttons for the next/previous item (the
##   mouse wheel), and small buttons for run, crouch, look back, bag,
##   journal and pause. Dragging anywhere else on the screen also looks
##   around, and tapping there interacts.
## - Every button just presses the same input action the keyboard does, so
##   remapping keys (ControlsManager) doesn't affect them.
## - Settings > CONTROLS: show them (Auto = after the screen is touched),
##   size, opacity, look speed, and Edit Touch Layout (drag them around).
##   The layout saves in user://controls.cfg.

extends CanvasLayer

const LAYER_PLAY := 40
## Above the pause and settings menus while editing (below Brightness).
const LAYER_EDIT := 115

## Every on-screen control. pos = centre as a fraction of the screen; r = radius
## in pixels at 100% size. kind: "dpad" (the move stick), "stick" or "button".
## Sizes: the game draws at 480 pixels tall, so on a phone held sideways a
## 19 pixel radius is only about 30 points across, under the ~44 a thumb needs.
const ELEMENTS: Array = [
	{"id": "dpad", "kind": "dpad", "sub": "move · push to run", "pos": Vector2(0.135, 0.74), "r": 58.0},
	{"id": "lean_left", "kind": "button", "action": "lean_left", "label": "Q", "sub": "lean", "pos": Vector2(0.05, 0.42), "r": 25.0},
	{"id": "lean_right", "kind": "button", "action": "lean_right", "label": "E", "sub": "lean", "pos": Vector2(0.22, 0.42), "r": 25.0},
	{"id": "sprint", "kind": "button", "action": "sprint", "label": "Run", "pos": Vector2(0.31, 0.88), "r": 27.0},
	{"id": "crouch", "kind": "button", "action": "crouch", "label": "Duck", "pos": Vector2(0.31, 0.66), "r": 27.0},
	{"id": "look", "kind": "stick", "label": "Look", "sub": "tap: interact", "pos": Vector2(0.865, 0.74), "r": 58.0},
	{"id": "use", "kind": "button", "action": "Keysound", "label": "F", "sub": "use", "pos": Vector2(0.69, 0.88), "r": 30.0},
	{"id": "item_prev", "kind": "button", "action": "scrollUp", "label": "<", "sub": "item", "pos": Vector2(0.66, 0.64), "r": 24.0},
	{"id": "item_next", "kind": "button", "action": "scrollDown", "label": ">", "sub": "item", "pos": Vector2(0.75, 0.53), "r": 24.0},
	{"id": "look_back", "kind": "button", "action": "look_back", "label": "Back", "pos": Vector2(0.69, 0.08), "r": 23.0},
	{"id": "bag", "kind": "button", "action": "Inventory", "label": "Bag", "pos": Vector2(0.775, 0.08), "r": 23.0},
	{"id": "journal", "kind": "button", "action": "journal", "label": "J", "pos": Vector2(0.86, 0.08), "r": 23.0},
	{"id": "pause", "kind": "button", "action": "ui_cancel", "label": "||", "pos": Vector2(0.945, 0.08), "r": 23.0},
]

## The move stick floats: a touch anywhere in this part of the screen (as a
## fraction of it, away from the buttons) starts it under the thumb, so there's
## no small target to find without looking.
const MOVE_ZONE := Rect2(0.0, 0.3, 0.42, 0.7)
## Pushed this far (0..1), mostly forward: run, the same as holding Run.
const RUN_PUSH := 0.95
## The movement actions' dead zone in project.godot; the stick is mapped past
## it so its whole travel walks (get_vector ignores strengths below it).
const ACTION_DEADZONE := 0.5

## A tap on the look stick (or the open screen) shorter than this, that
## barely moved, counts as Interact. Kept tight: a quick little flick to look
## around was picking things up (14 px / 0.3 s was about 11 points on a phone).
const TAP_TIME := 0.2
const TAP_MOVE := 7.0
## How much a drag on the open screen turns the view (radians per pixel at
## the default Touch Look Speed).
const SWIPE_TURN := 0.011

var _root: Control
var _font: Font
## id -> centre as a fraction of the screen (moved in the layout editor)
var _pos: Dictionary = {}
## Touch index -> {"id", "start", "time", "moved"}; "id" is "" for the open screen.
var _touches: Dictionary = {}
## action -> how many fingers hold it
var _held: Dictionary = {}
## The look stick's offset (-1..1), for drawing.
var _stick := Vector2.ZERO
## The move stick: the finger on it (-1 = none), its centre while held, its
## offset (-1..1), the strength last sent per action, and whether it's running.
var _move_finger := -1
var _move_base := Vector2.ZERO
var _move := Vector2.ZERO
var _move_sent: Dictionary = {}
var _auto_run := false
## Auto mode: shown once the screen is touched, hidden again by a key or mouse.
var _touch_seen := false
var _editing := false
## Paused: only the pause button shows (see _process).
var _menu_mode := false
var _drag_id := ""
## Taps while an enemy holds the player, each one an F press for the struggle
## (Enemy._struggle takes them with take_mash).
var _mash_taps := 0
var _edit_bar: Control

## The layout editor closed (Done or Back); the settings menu shows again.
signal edit_finished


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER_PLAY
	_font = load(UiManager.FONT_PATH)
	_touch_seen = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.draw.connect(_draw_controls)
	add_child(_root)
	_build_edit_bar()
	_load_layout()
	visible = false


func _process(_delta: float) -> void:
	var game := _in_game()
	# Paused (pause menu, settings): only the pause button stays, as Back -
	# the pause menu has no Resume button, Esc does it.
	var menu := not game and not _editing and get_tree().paused \
		and is_instance_valid(PlayerManager.player) and not PlayerManager.dying
	var show := _editing or (_wanted() and (game or menu))
	if menu != _menu_mode:
		_menu_mode = menu
		_release_all()
	if show != visible:
		visible = show
		if not show:
			_release_all()
	if visible:
		_root.queue_redraw()


## One struggle press from a tap, if there's one waiting.
func take_mash() -> bool:
	if not PlayerManager.grabbed:
		_mash_taps = 0
	if _mash_taps <= 0:
		return false
	_mash_taps -= 1
	return true

## Forgets taps made before the struggle started (while being turned around).
func clear_mash() -> void:
	_mash_taps = 0

## Whether the player is playing by touch (for prompts like "TAP" vs "F").
func in_use() -> bool:
	return _wanted()

func _wanted() -> bool:
	match int(SettingsManager.get_value("controls/touch")):
		1: return true
		2: return false
	return _touch_seen

func _in_game() -> bool:
	var player = PlayerManager.player
	return is_instance_valid(player) and player.is_inside_tree() and not get_tree().paused \
		and not PlayerManager.dying


## ---------------------------------------------------------------------
## Input
## ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# Auto mode follows what the player last used.
	if event is InputEventScreenTouch:
		_touch_seen = true
	elif (event is InputEventKey and event.pressed) or event is InputEventJoypadButton \
			or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION):
		if not _editing:
			_touch_seen = false

	if _editing:
		_edit_input(event)
		return
	# Grabbed: the controls are hidden (the player is "dying"), and the whole
	# screen is the F button - every tap is one press, however fast.
	if PlayerManager.grabbed and _wanted() and not get_tree().paused:
		if event is InputEventScreenTouch and event.pressed:
			_mash_taps += 1
			Input.vibrate_handheld(15)
		return
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		_touch_drag(event.index, event.position, event.relative)
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION \
			and not PlayerManager.MinigameMode and not _menu_mode:
		# The first finger also comes in as a mouse; these controls already
		# handle it, and a stray click would interact. Minigames still get it.
		get_viewport().set_input_as_handled()


func _touch_down(index: int, at: Vector2) -> void:
	var id := _element_at(at)
	if _move_finger == -1 and not _menu_mode and (id == "dpad" or (id == "" and _in_move_zone(at))):
		id = "dpad"
		_move_finger = index
		_move_base = at
	elif id == "dpad":
		id = ""  # a second finger there just looks around
	_touches[index] = {"id": id, "start": at, "time": Time.get_ticks_msec() / 1000.0, "moved": 0.0}
	if id == "":
		return
	var el := _element(id)
	match el.kind:
		"button":
			_press(el.action, true)
			Input.vibrate_handheld(12)
		"dpad":
			_update_move(at)
		"stick":
			_update_stick(at)


func _touch_drag(index: int, at: Vector2, relative: Vector2) -> void:
	if not _touches.has(index):
		return
	var t: Dictionary = _touches[index]
	t.moved = maxf(t.moved, at.distance_to(t.start))
	match t.id:
		"dpad":
			_update_move(at)
		"look":
			_update_stick(at)
		"":
			# Open screen: drag to look, like a mouse.
			var player = PlayerManager.player
			if is_instance_valid(player) and player.has_method("apply_look"):
				var speed := float(SettingsManager.get_value("controls/touch_look")) / 45.0
				player.apply_look(relative * SWIPE_TURN * speed / maxf(PlayerManager.Sensitivity, 0.0001))


func _touch_up(index: int, _at: Vector2) -> void:
	if not _touches.has(index):
		return
	var t: Dictionary = _touches[index]
	_touches.erase(index)
	var tap: bool = Time.get_ticks_msec() / 1000.0 - t.time < TAP_TIME and t.moved < TAP_MOVE
	match t.id:
		"dpad":
			_stop_move()
		"look":
			_stick = Vector2.ZERO
			ControlsManager.touch_look = Vector2.ZERO
			if tap:
				_tap("Interact")
		"":
			if tap:
				_tap("Interact")
		_:
			var el := _element(t.id)
			if not el.is_empty() and el.kind == "button":
				_press(el.action, false)


func _in_move_zone(at: Vector2) -> bool:
	return MOVE_ZONE.has_point(at / _root.size)

## Analog walking: a small push creeps, a full push walks, the edge runs.
func _update_move(at: Vector2) -> void:
	var r := _radius(_element("dpad"))
	var off := at - _move_base
	# A thumb that slides past the edge drags the stick along instead of
	# slipping off it.
	if off.length() > r:
		_move_base = at - off.normalized() * r
		off = at - _move_base
	var v := off / r
	if v.length() < 0.15:
		v = Vector2.ZERO
	_move = v
	var out := Vector2.ZERO
	if v != Vector2.ZERO:
		out = v.normalized() * lerpf(ACTION_DEADZONE, 1.0, v.length())
	_send_axis("left", maxf(-out.x, 0.0))
	_send_axis("right", maxf(out.x, 0.0))
	_send_axis("forward", maxf(-out.y, 0.0))
	_send_axis("backward", maxf(out.y, 0.0))
	var run := v.length() >= RUN_PUSH and -v.y > absf(v.x)
	if run != _auto_run:
		_auto_run = run
		_press("sprint", run)
		if run:
			Input.vibrate_handheld(20)

func _send_axis(action: String, strength: float) -> void:
	var was: float = _move_sent.get(action, 0.0)
	if is_equal_approx(was, strength) or (strength > 0.0 and absf(was - strength) < 0.02):
		return
	_move_sent[action] = strength
	_send(action, strength > 0.0, strength)

func _stop_move() -> void:
	for action in _move_sent:
		if _move_sent[action] > 0.0:
			_send(action, false)
	_move_sent.clear()
	if _auto_run:
		_auto_run = false
		_press("sprint", false)
	_move_finger = -1
	_move = Vector2.ZERO

func _update_stick(at: Vector2) -> void:
	var el := _element("look")
	var off := (at - _center(el)) / _radius(el)
	if off.length() > 1.0:
		off = off.normalized()
	_stick = off
	# Squared, so small pushes make fine adjustments.
	var turn := off * off.length()
	ControlsManager.touch_look = turn if off.length() > 0.12 else Vector2.ZERO


## Holds or lets go of an input action (several fingers can share one).
func _press(action: String, on: bool) -> void:
	var count: int = _held.get(action, 0)
	count = count + 1 if on else maxi(count - 1, 0)
	_held[action] = count
	if on and count == 1:
		_send(action, true)
	elif not on and count == 0:
		_send(action, false)

func _tap(action: String) -> void:
	Input.vibrate_handheld(12)
	_send(action, true)
	_send.call_deferred(action, false)

func _send(action: String, pressed: bool, strength: float = 1.0) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength if pressed else 0.0
	Input.parse_input_event(ev)

func _release_all() -> void:
	_stop_move()
	for action in _held:
		if _held[action] > 0:
			_send(action, false)
	_held.clear()
	_touches.clear()
	_stick = Vector2.ZERO
	ControlsManager.touch_look = Vector2.ZERO


## ---------------------------------------------------------------------
## Layout
## ---------------------------------------------------------------------

func _element(id: String) -> Dictionary:
	for el in ELEMENTS:
		if el.id == id:
			return el
	return {}

func _scale() -> float:
	return float(SettingsManager.get_value("controls/touch_size")) / 100.0

func _center(el: Dictionary) -> Vector2:
	return _pos.get(el.id, el.pos) * _root.size

func _radius(el: Dictionary) -> float:
	return el.r * _scale()

## The control under a point (a little bigger than drawn, for thumbs).
func _element_at(at: Vector2) -> String:
	var best := ""
	var best_d := INF
	for el in ELEMENTS:
		if _menu_mode and el.id != "pause":
			continue
		var d := at.distance_to(_center(el))
		var reach := _radius(el) * (1.25 if el.kind == "button" else 1.15) + 4.0
		if d < reach and d < best_d:
			best = el.id
			best_d = d
	return best

func _load_layout() -> void:
	var saved := ControlsManager.load_touch_layout()
	for el in ELEMENTS:
		if saved.get(el.id) is Vector2:
			_pos[el.id] = saved[el.id]

func _save_layout() -> void:
	ControlsManager.save_touch_layout(_pos)


## ---------------------------------------------------------------------
## Drawing
## ---------------------------------------------------------------------

func _draw_controls() -> void:
	var alpha := float(SettingsManager.get_value("controls/touch_opacity")) / 100.0
	if _editing:
		alpha = maxf(alpha, 0.85)
	var line := Color(UiManager.ACCENT_TEXT, alpha)
	var fill := Color(0, 0, 0, 0.35 * alpha)
	var lit := Color(UiManager.ACCENT_TEXT, 0.45 * alpha)
	var text := Color(1, 1, 1, alpha)
	for el in ELEMENTS:
		if _menu_mode and el.id != "pause":
			continue
		var c := _center(el)
		var r := _radius(el)
		match el.kind:
			"button":
				var down: bool = _held.get(el.action, 0) > 0 or _drag_id == el.id
				_root.draw_circle(c, r, lit if down else fill)
				_root.draw_arc(c, r, 0, TAU, 40, line, 2.0, true)
				_label(c, el.label, r * 0.7, text)
				var sub: String = "back" if _menu_mode else el.get("sub", "")
				if sub != "":
					_label(c + Vector2(0, r + 10), sub, 12.0, Color(text, alpha * 0.8))
			"dpad":
				# Drawn under the thumb while held; otherwise a fainter resting
				# spot that shows where the left thumb goes.
				var held := _move_finger != -1
				if held:
					c = _move_base
				var a := 1.0 if held or _editing else 0.6
				_root.draw_circle(c, r, Color(fill, fill.a * a))
				_root.draw_arc(c, r, 0, TAU, 48, lit if _auto_run else Color(line, line.a * a), 3.0 if _auto_run else 2.0, true)
				# Faint arrows, so it still reads as "move" at rest.
				for dir: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
					var tip := c + dir * r * 0.9
					var side := Vector2(-dir.y, dir.x) * r * 0.1
					var back := c + dir * r * 0.74
					_root.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color(line, line.a * a * 0.7))
				var knob := c + _move * r * 0.6
				_root.draw_circle(knob, r * 0.38, lit if _move != Vector2.ZERO else Color(0, 0, 0, 0.4 * alpha * a))
				_root.draw_arc(knob, r * 0.38, 0, TAU, 32, Color(line, line.a * a), 2.0, true)
				if not held:
					_label(c + Vector2(0, r + 10), el.sub, 12.0, Color(text, alpha * 0.8 * a))
				elif _auto_run:
					_label(c + Vector2(0, -r - 8), "RUN", 12.0, text)
			"stick":
				_root.draw_circle(c, r, fill)
				_root.draw_arc(c, r, 0, TAU, 48, line, 2.0, true)
				var knob := c + _stick * r * 0.6
				_root.draw_circle(knob, r * 0.38, lit if _stick != Vector2.ZERO else Color(0, 0, 0, 0.4 * alpha))
				_root.draw_arc(knob, r * 0.38, 0, TAU, 32, line, 2.0, true)
				_label(knob, el.label, 13.0, text)
				_label(c + Vector2(0, r + 10), el.sub, 12.0, Color(text, alpha * 0.8))
	if _editing:
		_label(Vector2(_root.size.x / 2.0, _root.size.y * 0.32), "Drag the buttons to move them", 16.0, Color.WHITE)

func _label(center: Vector2, s: String, font_size: float, color: Color) -> void:
	var px := int(maxf(font_size, 8.0))
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := center + Vector2(-w / 2.0, px * 0.35)
	_root.draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## ---------------------------------------------------------------------
## Layout editor (Settings > CONTROLS > Edit Touch Layout)
## ---------------------------------------------------------------------

func start_edit() -> void:
	_release_all()
	_editing = true
	layer = LAYER_EDIT
	_edit_bar.visible = true
	visible = true

func _stop_edit() -> void:
	_editing = false
	_drag_id = ""
	layer = LAYER_PLAY
	_edit_bar.visible = false
	_save_layout()
	edit_finished.emit()

## Whether the layout editor is open (the settings menu stays hidden and
## ignores Back until it closes).
func is_editing() -> bool:
	return _editing

func _edit_input(event: InputEvent) -> void:
	# The first finger comes in as a mouse too, so the mouse covers both.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Presses and releases on the button row go to its buttons (a button
		# only fires on release, so swallowing that broke Done).
		if _drag_id == "" and _edit_row.get_global_rect().has_point(event.position):
			return
		if event.pressed:
			_drag_id = _element_at(event.position)
		else:
			_drag_id = ""
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag_id != "":
		var size := _root.size
		var p: Vector2 = event.position.clamp(Vector2.ZERO, size) / size
		_pos[_drag_id] = p
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_stop_edit()
		get_viewport().set_input_as_handled()

func _build_edit_bar() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.55)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_edit_bar = backdrop
	add_child(backdrop)
	move_child(backdrop, 0)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = 172
	row.add_theme_constant_override("separation", 10)
	backdrop.add_child(row)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.9)
	box.border_color = UiManager.ACCENT_TEXT
	box.set_border_width_all(2)
	box.set_content_margin_all(6)
	for b in [["Smaller", -10], ["Bigger", 10], ["Reset", 0], ["Done", null]]:
		var button := Button.new()
		button.text = b[0]
		button.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, box)
		button.add_theme_font_override("font", _font_or_default())
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_color_override("font_color", UiManager.ACCENT_TEXT)
		button.add_theme_color_override("font_hover_color", Color.WHITE)
		var step = b[1]
		button.pressed.connect(func():
			AudioManager.play_sound(AudioManager.GetKeyPress())
			if step == null:
				_stop_edit()
			elif step == 0:
				_pos.clear()
				SettingsManager.set_value("controls/touch_size", 100)
			else:
				SettingsManager.set_value("controls/touch_size", float(SettingsManager.get_value("controls/touch_size")) + step))
		row.add_child(button)
	backdrop.visible = false
	# The backdrop is the bar's parent, so it's only shown while editing; the
	# bar's own rect (for clicks) is the row.
	_edit_bar = backdrop
	_edit_row = row

var _edit_row: Control

func _font_or_default() -> Font:
	return _font if _font else ThemeDB.fallback_font
