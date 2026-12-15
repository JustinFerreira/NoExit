## No Exit
## Overtime Studios
## Last updated 12/8/26 by Justin Ferreira
## Touch Controls (autoload)
## - On-screen controls for phones and tablets: a move stick that appears
##   wherever the left thumb lands, lean buttons beside it, a look stick on
##   the right with a Use button (interact) and an F button (use the held
##   item) next to it, two buttons for the next/previous item (the mouse
##   wheel), and small buttons for run, crouch, look back, bag, journal and
##   pause. Dragging anywhere else on the screen also looks around, and a
##   quick tap there interacts. A finger that starts on the move stick, the
##   look stick or a button never interacts (eats_click: the click the phone
##   makes from the first finger is ignored by the player).
## - Run is a switch: tap it on (it lights up, "on" under it, the move
##   stick's ring goes red with RUN over it), tap it off. Running out of
##   stamina stops it with the toggle-sprint setting.
## - In a minigame only the pause button shows, as an Exit (X) button; in a
##   menu only it shows, as Back.
## - Everything is laid out inside UiManager.safe_rect (clear of the notch).
## - Every button just presses the same input action the keyboard does, so
##   remapping keys (ControlsManager) doesn't affect them.
## - Settings > GAME: show them (Auto = after the screen is touched),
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
	{"id": "dpad", "kind": "dpad", "sub": "move", "pos": Vector2(0.135, 0.74), "r": 58.0},
	{"id": "lean_left", "kind": "button", "action": "lean_left", "label": "Q", "sub": "lean", "pos": Vector2(0.05, 0.42), "r": 25.0},
	{"id": "lean_right", "kind": "button", "action": "lean_right", "label": "E", "sub": "lean", "pos": Vector2(0.22, 0.42), "r": 25.0},
	{"id": "sprint", "kind": "button", "action": "sprint", "label": "Run", "toggle": true, "pos": Vector2(0.31, 0.88), "r": 27.0},
	{"id": "crouch", "kind": "button", "action": "crouch", "label": "Duck", "pos": Vector2(0.31, 0.66), "r": 27.0},
	{"id": "look", "kind": "stick", "label": "Look", "sub": "look", "pos": Vector2(0.865, 0.74), "r": 58.0},
	{"id": "interact", "kind": "button", "action": "Interact", "label": "Use", "sub": "interact", "pos": Vector2(0.92, 0.42), "r": 30.0},
	{"id": "use", "kind": "button", "action": "Keysound", "label": "F", "sub": "item", "pos": Vector2(0.69, 0.88), "r": 30.0},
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
## The movement actions' dead zone in project.godot; the stick is mapped past
## it so its whole travel walks (get_vector ignores strengths below it).
const ACTION_DEADZONE := 0.5

## A tap on the open screen shorter than this, that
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
## offset (-1..1) and the strength last sent per action.
var _move_finger := -1
var _move_base := Vector2.ZERO
var _move := Vector2.ZERO
var _move_sent: Dictionary = {}
## Run switched on (hold-to-run setting: "sprint" is held while it is; the
## toggle setting keeps its own state in Player.is_sprinting).
var _run_on := false
## The finger the phone also turns into a mouse click (the first one down),
## when it went down, and when these controls last pressed Interact
## themselves - see eats_click.
var _emu_finger := -1
var _emu_frame := -100
var _own_click_frame := -100
## Auto mode: shown once the screen is touched, hidden again by a key or mouse.
var _touch_seen := false
var _editing := false
## Paused: only the pause button shows (see _process).
var _menu_mode := false
## Paused or in a minigame: only the pause button shows (Back / Exit).
var _solo := false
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
	var shown := _editing or (_wanted() and (game or menu))
	var solo := menu or (game and (PlayerManager.MinigameMode or UiManager.top_screen() == "computer"))
	if menu != _menu_mode or solo != _solo:
		_menu_mode = menu
		_solo = solo
		_release_all()
	if shown != visible:
		visible = shown
		if not shown:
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

## True while the click the phone makes from the first finger is really a
## finger on the move stick, look stick or a button (or a drag on the open
## screen): UiManager.click_blocked then keeps it from interacting. Interact
## presses these controls make themselves (the Use button, a quick tap on
## the open screen) still count.
func eats_click() -> bool:
	if not visible or _solo or _editing:
		return false
	var f := Engine.get_physics_frames()
	if f - _own_click_frame <= 2:
		return false
	return _emu_finger != -1 or f - _emu_frame <= 2

## Whether the player is playing by touch (for prompts like "TAP" vs "F").
func in_use() -> bool:
	return _wanted()

func _wanted() -> bool:
	match int(SettingsManager.get_value("controls/touch")):
		1: return true
		2: return false
	return _touch_seen

func _in_game() -> bool:
	var player: Variant = PlayerManager.player
	return is_instance_valid(player) and player.is_inside_tree() and not get_tree().paused \
		and not PlayerManager.dying


## ---------------------------------------------------------------------
## Input
## ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# Auto mode follows what the player last used.
	if event is InputEventScreenTouch:
		_touch_seen = true
		# (the same rule Godot uses to pick the finger it turns into a mouse)
		if event.pressed and _emu_finger == -1:
			_emu_finger = event.index
			_emu_frame = Engine.get_physics_frames()
		elif not event.pressed and event.index == _emu_finger:
			_emu_finger = -1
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
	if _solo and id == "":
		return   # the minigame / menu takes the touch itself (as a mouse)
	if _move_finger == -1 and not _solo and (id == "dpad" or (id == "" and _in_move_zone(at))):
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
			if el.get("toggle", false):
				_toggle_run()
			else:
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
			var player: Variant = PlayerManager.player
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
		"":
			if tap:
				_tap("Interact")
		_:
			var el := _element(t.id)
			if not el.is_empty() and el.kind == "button" and not el.get("toggle", false):
				_press(el.action, false)


func _in_move_zone(at: Vector2) -> bool:
	var s := _safe()
	var f := (at - s.position) / s.size
	# the strip under the notch / home bar counts too
	return MOVE_ZONE.has_point(Vector2(maxf(f.x, 0.0), minf(f.y, 0.999)))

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

func _send_axis(action: String, strength: float) -> void:
	var was: float = _move_sent.get(action, 0.0)
	if is_equal_approx(was, strength) or (strength > 0.0 and absf(was - strength) < 0.02):
		return
	_move_sent[action] = strength
	_send(action, strength > 0.0, strength)

func _stop_move() -> void:
	for action: Variant in _move_sent:
		if _move_sent[action] > 0.0:
			_send(action, false)
	_move_sent.clear()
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


## The Run switch. Hold-to-run setting: "sprint" stays held while it's on.
## Toggle setting: each tap is one press, and the game flips its own state.
func _toggle_run() -> void:
	if PlayerManager.Hold_Shift:
		_run_on = not _run_on
		_send("sprint", _run_on)
	else:
		_tap("sprint")

## Is running switched on (what the Run button and the move stick show)?
func _running() -> bool:
	if PlayerManager.Hold_Shift:
		return _run_on
	var player: Variant = PlayerManager.player
	return is_instance_valid(player) and player.is_sprinting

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
	if action == "Interact" and pressed:
		_own_click_frame = Engine.get_physics_frames()
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength if pressed else 0.0
	Input.parse_input_event(ev)

func _release_all() -> void:
	_stop_move()
	if _run_on:
		_run_on = false
		_send("sprint", false)
	for action: Variant in _held:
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
	for el: Variant in ELEMENTS:
		if el.id == id:
			return el
	return {}

func _scale() -> float:
	return float(SettingsManager.get_value("controls/touch_size")) / 100.0

func _center(el: Dictionary) -> Vector2:
	var s := _safe()
	return s.position + _pos.get(el.id, el.pos) * s.size

## Where the controls go: clear of the notch / home bar.
func _safe() -> Rect2:
	var s: Rect2 = UiManager.safe_rect
	return s if s.size.x > 0.0 and s.size.y > 0.0 else Rect2(Vector2.ZERO, _root.size)

func _radius(el: Dictionary) -> float:
	return el.r * _scale()

## The control under a point (a little bigger than drawn, for thumbs).
func _element_at(at: Vector2) -> String:
	var best := ""
	var best_d := INF
	for el: Variant in ELEMENTS:
		if _solo and el.id != "pause":
			continue
		var d := at.distance_to(_center(el))
		var reach := _radius(el) * (1.25 if el.kind == "button" else 1.15) + 4.0
		if d < reach and d < best_d:
			best = el.id
			best_d = d
	return best

func _load_layout() -> void:
	var saved := ControlsManager.load_touch_layout()
	for el: Variant in ELEMENTS:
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
	for el: Variant in ELEMENTS:
		if _solo and el.id != "pause":
			continue
		var c := _center(el)
		var r := _radius(el)
		match el.kind:
			"button":
				var toggle: bool = el.get("toggle", false)
				var down: bool = _held.get(el.action, 0) > 0 or _drag_id == el.id or (toggle and _running())
				# Use lights up while the crosshair is on something usable.
				if el.id == "interact" and not down and _aiming_at_usable():
					down = true
				_root.draw_circle(c, r, lit if down else fill)
				_root.draw_arc(c, r, 0, TAU, 40, line, 3.0 if toggle and down else 2.0, true)
				var exit: bool = el.id == "pause" and _solo and not _menu_mode
				_label(c, "X" if exit else el.label, r * 0.7, text)
				var sub: String = el.get("sub", "")
				if el.id == "pause" and _solo:
					sub = "exit" if exit else "back"
				elif toggle:
					sub = "on" if _running() else "off"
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
				var run := _running()
				_root.draw_arc(c, r, 0, TAU, 48, lit if run else Color(line, line.a * a), 3.0 if run else 2.0, true)
				# Faint arrows, so it still reads as "move" at rest.
				for dir: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
					var tip := c + dir * r * 0.9
					var side := Vector2(-dir.y, dir.x) * r * 0.1
					var back := c + dir * r * 0.74
					_root.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color(line, line.a * a * 0.7))
				var knob := c + _move * r * 0.6
				_root.draw_circle(knob, r * 0.38, lit if _move != Vector2.ZERO else Color(0, 0, 0, 0.4 * alpha * a))
				_root.draw_arc(knob, r * 0.38, 0, TAU, 32, Color(line, line.a * a), 2.0, true)
				if run:
					_label(c + Vector2(0, -r - 8), "RUN", 12.0, text)
				if not held:
					_label(c + Vector2(0, r + 10), el.sub, 12.0, Color(text, alpha * 0.8 * a))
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

func _aiming_at_usable() -> bool:
	var player: Variant = PlayerManager.player
	return is_instance_valid(player) and player.get("_hand") != null and player._hand.visible

func _label(center: Vector2, s: String, font_size: float, color: Color) -> void:
	var px := int(maxf(font_size, 8.0))
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := center + Vector2(-w / 2.0, px * 0.35)
	_root.draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## ---------------------------------------------------------------------
## Layout editor (Settings > GAME > Edit Touch Layout)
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
		var s := _safe()
		var p: Vector2 = ((event.position - s.position) / s.size).clamp(Vector2.ZERO, Vector2.ONE)
		_pos[_drag_id] = p
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		# Godot 4.8 buttons take the touch itself, not the mouse made from it
		if not (_drag_id == "" and _edit_row.get_global_rect().has_point(event.position)):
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
	for b: Variant in [["Smaller", -10], ["Bigger", 10], ["Reset", 0], ["Done", null]]:
		var button := Button.new()
		button.text = b[0]
		button.focus_mode = Control.FOCUS_NONE
		for state: Variant in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, box)
		button.add_theme_font_override("font", _font_or_default())
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_color_override("font_color", UiManager.ACCENT_TEXT)
		button.add_theme_color_override("font_hover_color", Color.WHITE)
		var step: Variant = b[1]
		button.pressed.connect(func() -> void:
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
