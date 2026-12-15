## No Exit
## Overtime Studios
## Desk Computer
## - The computer on the player's desk (rogue office - OfficeJobs puts this
##   on it). Its desktop - "OVERTIME OS" - is drawn on the monitor's own glass
##   (a SubViewport on a quad, GLASS below), also seen from across the room.
##   Click it: the view moves in until the monitor fills it (a camera of its
##   own, ZOOM_TIME) and clicks and touches go to what's on the glass: an
##   Email icon (the inbox: click a message to read it, "< Inbox" to go back,
##   "X" to close the app) and a couple that don't do much. "Log off" (or Esc
##   / right click) and the view comes back.
## - The emails are EMAILS below.
## - Read ones stay read for the run (RogueRun.office_data["read_mail"]).

extends Interactable

## Seconds the view takes to move in / out.
const ZOOM_TIME := 0.7
## The glass of the monitor in the computer model's own units: its top left,
## top right and bottom left corners as you face it.
const GLASS := [Vector3(-21.727, 61.143, -1.4476), Vector3(21.724, 61.143, -1.4476), Vector3(-21.727, 28.435, 1.99)]
## The desktop's size in pixels, and how much of the view's height it fills
## zoomed in (the game's view is 480 high: this way its text is about 1:1).
const SCREEN_SIZE := Vector2i(528, 400)
const SCREEN_FILL := 400.0 / 480.0
## Which way the screen faces (world) - towards the player's chair.
const SCREEN_FACING := Vector3(-1, 0, 0)
const FONT := preload("res://Assets/Fonts/Perfect_DOS_VGA_437.ttf")

const EMAILS := [
	{"from": "HR Department", "subject": "Mandatory Overtime", "body": "Team,\n\nAs discussed, everyone will be staying late until the quarter closes. Please do not use the stairwell; it is closed for repairs. The elevator to the parking garage remains in service.\n\nIf you notice a colleague has not returned from the garage, there is no need to report it. HR is aware.\n\nThank you for your continued dedication.\n\n- HR"},
	{"from": "Facilities", "subject": "Garage lighting", "body": "Hi all,\n\nSeveral lights on the lower garage levels are out again. A ticket has been raised.\n\nUntil then, please do not linger down there, and lock your car as soon as you get in.\n\nFacilities"},
	{"from": "Gus (Break Room)", "subject": "STAMINA CHARGES - 5 COINS", "body": "hey\n\nrunning low on breath down in the garage? i got stamina charges. 5 coins each. break room, by the kitchen.\n\nno refunds\n\n- gus"},
	{"from": "IT Support", "subject": "Your password has expired", "body": "Your password expired -3 days ago.\n\nPlease change it at your earliest convenience. Do not reply to this message. Do not turn off your computer. Do not look behind you.\n\nIT Support\n(automated message)"},
	{"from": "Facilities", "subject": "RE: coffee on the floor", "body": "To whoever keeps spilling coffee by the kitchen:\n\nThe janitor has asked me to pass on that he has 'had it'. Please use a lid.\n\nAlso: there is a revolver in the kitchen fridge. Nobody knows whose it is. Please do not touch it.\n\nFacilities"},
	{"from": "(no sender)", "subject": "dont go down there", "body": "it waits by the cars\n\nit is faster than you think\n\nif it grabs you, FIGHT. hit F as hard as you can\n\nthe ones who stood still never came back up"},
]

var _busy := false
var _cam: Camera3D
var _home := Transform3D()
var _keys: Node
var _glass: MeshInstance3D
var _screen: SubViewport
var _desktop: Control
var _app: Control
var _email_icon: Label

func _ready() -> void:
	super._ready()
	_build_screen()

## ---------------------------------------------------------------------
## In and out
## ---------------------------------------------------------------------

func _on_interacted(_body: Variant) -> void:
	if _busy or UiManager.any_screen_open() or not is_instance_valid(PlayerManager.player):
		return
	# only from in front of the screen (not through the cubicle behind it)
	var screen := _glass.global_position
	var to_player: Vector3 = PlayerManager.player.global_position - screen
	to_player.y = 0.0
	if to_player.dot(SCREEN_FACING) < 0.2:
		UiManager.say("I'd have to sit at my desk to use that.")
		return
	_busy = true
	PlayerManager.InAnimation = true
	set_outline_blocked(true)
	var pcam: Camera3D = PlayerManager.player.CAMERA
	_cam = Camera3D.new()
	_cam.name = "ComputerCam"
	_cam.fov = pcam.fov
	_cam.near = 0.02
	get_tree().current_scene.add_child(_cam)
	_home = pcam.global_transform
	_cam.global_transform = _home
	_cam.current = true
	await _move(_home, _view())
	UiManager.open_screen("computer", false, true)
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_keys = _Input.new()
	_keys.on_exit = _log_off
	_keys.pass_on = _pass_on
	add_child(_keys)

func _view() -> Transform3D:
	var up := _glass.global_basis.y
	var away := up.length() / SCREEN_FILL * 0.5 / tan(deg_to_rad(_cam.fov * 0.5))
	var facing := _glass.global_basis.z.normalized()
	return Transform3D(Basis.looking_at(-facing, up), _glass.global_position + facing * away)

func _move(from: Transform3D, to: Transform3D) -> void:
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: if is_instance_valid(_cam): _cam.global_transform = from.interpolate_with(to, k), 0.0, 1.0, ZOOM_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

func _log_off() -> void:
	if _keys == null:
		return
	_keys.queue_free()
	_keys = null
	if is_instance_valid(_app):
		_app.free()
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	UiManager.close_screen("computer")
	await _move(_cam.global_transform, PlayerManager.player.CAMERA.global_transform if is_instance_valid(PlayerManager.player) else _home)
	if is_instance_valid(PlayerManager.player):
		PlayerManager.player.CAMERA.current = true
	_cam.queue_free()
	PlayerManager.InAnimation = false
	set_outline_blocked(false)
	_busy = false

## ---------------------------------------------------------------------
## The screen
## ---------------------------------------------------------------------

func _read() -> Array:
	var d: Dictionary = RogueRun.office_data
	if not d.has("read_mail"):
		d["read_mail"] = []
	return d.read_mail

func _build_screen() -> void:
	_screen = SubViewport.new()
	_screen.size = SCREEN_SIZE
	_screen.disable_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen)
	# a unit quad stretched over the glass, just in front of it
	_glass = MeshInstance3D.new()
	_glass.mesh = QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _screen.get_texture()
	_glass.material_override = mat
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var model := get_parent() as MeshInstance3D
	var right: Vector3 = GLASS[1] - GLASS[0]
	var up: Vector3 = GLASS[0] - GLASS[2]
	var out := right.cross(up).normalized()
	model.add_child.call_deferred(_glass)
	_glass.transform = Transform3D(Basis(right, up, out), (GLASS[1] + GLASS[2]) * 0.5 + out * 0.2)
	var screen := ColorRect.new()
	screen.color = Color(0.0, 0.38, 0.42)
	screen.size = SCREEN_SIZE
	_screen.add_child(screen)
	_desktop = screen
	# top bar
	var bar := ColorRect.new()
	bar.color = Color(0.75, 0.75, 0.72)
	bar.size = Vector2(SCREEN_SIZE.x, 34)
	screen.add_child(bar)
	var title := _label("OVERTIME OS 3.1   -   Workstation 0451", 18, Color(0.1, 0.1, 0.1))
	title.position = Vector2(12, 6)
	bar.add_child(title)
	var clock := _label("11:47 PM", 18, Color(0.1, 0.1, 0.1))
	clock.position = Vector2(SCREEN_SIZE.x - 100, 6)
	bar.add_child(clock)
	# icons
	_email_icon = _icon(screen, Vector2(40, 60), "", Color(0.95, 0.85, 0.35), _open_email)
	_update_unread()
	_icon(screen, Vector2(40, 170), "My Documents", Color(0.85, 0.75, 0.45), func() -> void: _popup("Access denied.\nContact your administrator."))
	_icon(screen, Vector2(40, 280), "Recycle Bin", Color(0.7, 0.75, 0.8), func() -> void: _popup("The Recycle Bin is empty.\nIt was emptied by someone else."))
	# log off
	var off := _button("Log off", 18)
	off.position = Vector2(SCREEN_SIZE) - Vector2(140, 54)
	off.size = Vector2(120, 36)
	off.pressed.connect(_log_off)
	screen.add_child(off)

func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	# (this font draws the line break of an empty line as a symbol - give
	# empty lines a space)
	l.text = text.replace("\n\n", "\n \n")
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	# dark text on a light key, a blue one under the mouse
	for state: Variant in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.88, 0.88, 0.86), "hover": Color(0.1, 0.15, 0.45), "pressed": Color(0.05, 0.08, 0.3)}[state]
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	return b

## "Email (n)" - the unread count.
func _update_unread() -> void:
	var unread := 0
	for i in EMAILS.size():
		if not i in _read():
			unread += 1
	if is_instance_valid(_email_icon):
		_email_icon.text = "Email" + (" (%d)" % unread if unread > 0 else "")

func _icon(parent: Control, at: Vector2, text: String, col: Color, action: Callable) -> Label:
	var box := Button.new()
	box.flat = true
	box.focus_mode = Control.FOCUS_NONE
	box.position = at
	box.size = Vector2(130, 100)
	parent.add_child(box)
	var pic := ColorRect.new()
	pic.color = col
	pic.position = Vector2(35, 4)
	pic.size = Vector2(60, 50)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pic)
	var l := _label(text, 16, Color(1, 1, 1))
	l.position = Vector2(0, 62)
	l.size = Vector2(130, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	box.pressed.connect(action)
	return l

## A click, touch or mouse move on the view, handed to the glass under it.
func _pass_on(event: InputEvent) -> void:
	var b := _glass.global_transform
	var from := _cam.unproject_position(b * Vector3(-0.5, 0.5, 0))
	var to := _cam.unproject_position(b * Vector3(0.5, -0.5, 0))
	var k := Vector2(SCREEN_SIZE) / (to - from)
	_screen.push_input(event.xformed_by(Transform2D(0.0, k, 0.0, -from * k)), true)

## An app window's size: most of the screen, whatever the resolution.
func _app_size() -> Vector2:
	return Vector2(minf(_desktop.size.x - 40, 900), minf(_desktop.size.y - 60, 560))

## A window on the desktop (title bar with an X).
func _window(title_text: String, size: Vector2) -> Control:
	if is_instance_valid(_app):
		_app.queue_free()
	var win := ColorRect.new()
	win.color = Color(0.82, 0.82, 0.8)
	win.size = size
	win.position = (_desktop.size - size) * 0.5 + Vector2(0, 10)
	_desktop.add_child(win)
	var bar := ColorRect.new()
	bar.color = Color(0.1, 0.15, 0.45)
	bar.size = Vector2(size.x, 30)
	win.add_child(bar)
	var t := _label(title_text, 16, Color(1, 1, 1))
	t.position = Vector2(8, 5)
	bar.add_child(t)
	var x := _button("X", 14)
	x.position = Vector2(size.x - 34, 2)
	x.size = Vector2(30, 26)
	x.pressed.connect(func() -> void: if is_instance_valid(win): win.queue_free())
	bar.add_child(x)
	_app = win
	return win

func _popup(text: String) -> void:
	var win := _window("System", Vector2(420, 170))
	var l := _label(text, 18, Color(0.1, 0.1, 0.1))
	l.position = Vector2(20, 50)
	win.add_child(l)

func _open_email() -> void:
	var win := _window("Email - Inbox", _app_size())
	var list := VBoxContainer.new()
	list.position = Vector2(12, 42)
	list.size = Vector2(win.size.x - 24, win.size.y - 54)
	win.add_child(list)
	for i in EMAILS.size():
		var e: Dictionary = EMAILS[i]
		var unread: bool = not i in _read()
		var b := _button("%s %-18s  %s" % ["*" if unread else " ", e.from, e.subject], 16)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_open_message.bind(i))
		list.add_child(b)

func _open_message(i: int) -> void:
	if not i in _read():
		_read().append(i)
	_update_unread()
	var e: Dictionary = EMAILS[i]
	var win := _window("Email - " + e.subject, _app_size())
	var back := _button("< Inbox", 16)
	back.position = Vector2(12, 40)
	back.pressed.connect(_open_email)
	win.add_child(back)
	var head := _label("From: %s\nSubject: %s" % [e.from, e.subject], 16, Color(0.1, 0.1, 0.1))
	head.position = Vector2(14, 82)
	win.add_child(head)
	# the message itself scrolls if it's longer than the window
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 128)
	scroll.size = Vector2(win.size.x - 24, win.size.y - 138)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	win.add_child(scroll)
	var body := _label(e.body, 16, Color(0.1, 0.1, 0.1))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(scroll.size.x - 18, 0)
	scroll.add_child(body)

## Esc / right click: log off. Anything else with a place on the view goes to
## the glass.
class _Input extends Node:
	var on_exit: Callable
	var pass_on: Callable
	func _input(event: InputEvent) -> void:
		var esc: bool = event.is_action_pressed("ui_cancel")   # Esc, or the phone's exit button
		var rmb: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
		if esc or rmb:
			get_viewport().set_input_as_handled()
			on_exit.call()
		elif event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
			pass_on.call(event)
