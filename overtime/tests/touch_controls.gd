## No Exit
## Overtime Studios
## Touch controls test
## - Checks the floating move stick: a thumb on the left side walks, a half
##   push walks at half speed, the edge runs, letting go stops, and a press on
##   a button there doesn't start the stick.
## - Run from the overtime folder:
##     godot --headless -s tests/touch_controls.gd
##   Prints each failure; exits 1 if any failed, 0 if all passed.

extends SceneTree

var _failed := 0

func _initialize() -> void:
	# autoloads aren't ready until the first frame
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)

func _walk() -> Vector2:
	return Input.get_vector("left", "right", "forward", "backward")

func _run() -> void:
	var tc = root.get_node("TouchControls")
	var size: Vector2 = tc._root.size
	var r: float = tc._radius(tc._element("dpad"))
	var start := Vector2(size.x * 0.15, size.y * 0.75)

	tc._touch_down(0, start)
	_check(tc._move_finger == 0, "a touch on the left side starts the move stick")
	await process_frame
	_check(_walk() == Vector2.ZERO, "touching down alone doesn't walk")

	tc._touch_drag(0, start + Vector2(0, -r * 0.5), Vector2.ZERO)
	await process_frame
	_check(absf(_walk().y + 0.5) < 0.05, "half a push walks at half speed (got %s)" % _walk())
	_check(not Input.is_action_pressed("sprint"), "half a push doesn't run")

	tc._touch_drag(0, start + Vector2(0, -r * 2.0), Vector2.ZERO)
	await process_frame
	_check(_walk().y < -0.95, "a full push walks at full speed (got %s)" % _walk())
	_check(Input.is_action_pressed("sprint"), "pushing to the edge runs")

	tc._touch_drag(0, start + Vector2(r * 3.0, -r * 2.0), Vector2.ZERO)
	await process_frame
	_check(_walk().x > 0.9 and not Input.is_action_pressed("sprint"), "sideways at the edge strafes without running (got %s)" % _walk())

	tc._touch_up(0, start)
	await process_frame
	_check(_walk() == Vector2.ZERO, "letting go stops (got %s)" % _walk())
	_check(not Input.is_action_pressed("sprint"), "letting go stops running")
	_check(tc._move_finger == -1, "letting go frees the stick")

	var lean: Vector2 = tc._center(tc._element("lean_left"))
	tc._touch_down(1, lean)
	_check(tc._move_finger == -1, "a button in the left area doesn't start the stick")
	await process_frame
	_check(Input.is_action_pressed("lean_left"), "the lean button still presses")
	tc._touch_up(1, lean)

	# Grabbed: a tap anywhere is one F press for the struggle.
	var pm = root.get_node("PlayerManager")
	var was_setting = root.get_node("SettingsManager").get_value("controls/touch")
	root.get_node("SettingsManager").set_value("controls/touch", 1)
	pm.grabbed = true
	tc.clear_mash()
	for i in 3:
		var tap := InputEventScreenTouch.new()
		tap.index = i
		tap.pressed = true
		tap.position = size * 0.5
		tc._input(tap)
	var got := 0
	while tc.take_mash():
		got += 1
	_check(got == 3, "three taps while grabbed are three presses (got %d)" % got)
	pm.grabbed = false
	root.get_node("SettingsManager").set_value("controls/touch", was_setting)

	print("touch controls: %s" % ("all passed" if _failed == 0 else "%d failed" % _failed))
	quit(1 if _failed else 0)
