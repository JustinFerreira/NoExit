## No Exit
## Overtime Studios
## Touch layout editor test
## - Opens Settings, starts Edit Touch Layout, and checks that the editor
##   hides the settings folder, Back closes the editor (not settings), a
##   finger drag moves a control, and Done closes the editor and saves.
## - Run from the overtime folder:
##     godot --headless -s tests/touch_layout_editor.gd

extends SceneTree

var _failed := 0

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)

## A finger tap, sent the way the phone sends it: a touch plus the mouse
## click Godot makes from it.
func _tap(at: Vector2) -> void:
	for pressed: Variant in [true, false]:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.position = _win(at)
		t.pressed = pressed
		Input.parse_input_event(t)
		await process_frame
		await process_frame

## Input events come in window pixels; the game draws at 640x480 scaled up.
func _win(at: Vector2) -> Vector2:
	return root.get_final_transform() * at

func _button(parent: Node, text: String) -> Button:
	for n in parent.find_children("*", "Button", true, false):
		if n.text == text:
			return n
	return null

func _run() -> void:
	var tc := root.get_node("TouchControls")
	var settings: Control = load("res://Menus/SettingsMenu.tscn").instantiate()
	var menu_layer := CanvasLayer.new()
	menu_layer.layer = 50
	root.add_child(menu_layer)
	menu_layer.add_child(settings)
	settings.visible = true
	await process_frame
	await process_frame

	var edit := _button(settings, "Edit Touch Layout")
	var folder: Control = settings.get_node("CenterContainer")
	edit.pressed.emit()
	await process_frame
	_check(tc.visible and tc._editing, "the editor opens")
	_check(not folder.visible, "the settings folder hides while editing")

	# Back (Esc / phone back) closes the editor, not the settings menu.
	var back := InputEventAction.new()
	back.action = "ui_cancel"
	back.pressed = true
	Input.parse_input_event(back)
	await process_frame
	await process_frame
	_check(not tc._editing, "Back closes the editor")
	_check(settings.visible and folder.visible, "Back leaves settings open and shows it again")

	edit.pressed.emit()
	await process_frame

	# Drag one control with a finger, then Done.
	var start: Vector2 = tc._center(tc._element("bag"))
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.position = _win(start)
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = _win(start + Vector2(0, 120))
	drag.relative = drag.position - down.position
	Input.parse_input_event(drag)
	await process_frame
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = drag.position
	Input.parse_input_event(up)
	await process_frame
	_check(tc._center(tc._element("bag")).distance_to(start + Vector2(0, 120)) < 2.0, "a finger drag moves a control (at %s)" % tc._center(tc._element("bag")))

	var done := _button(tc, "Done")
	_check(done != null, "Done is on screen")
	if done:
		await _tap(done.get_global_rect().get_center())
	_check(not tc._editing, "Done closes the editor")
	var saved: Dictionary = root.get_node("ControlsManager").load_touch_layout()
	_check(saved.has("bag"), "Done saves the moved control")

	root.get_node("ControlsManager").save_touch_layout({})
	print("touch layout editor: %s" % ("all passed" if _failed == 0 else "%d failed" % _failed))
	root.get_node("GameState").quit_game(1 if _failed else 0)
