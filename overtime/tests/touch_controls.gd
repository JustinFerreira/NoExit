## No Exit
## Overtime Studios
## Touch controls test
## - Checks the floating move stick: a thumb on the left side walks, a half
##   push walks at half speed, the edge doesn't run, letting go stops, and a
##   press on a button there doesn't start the stick.
## - The Run button is a switch (tap on, tap off), the phone's mouse click
##   from a finger on the controls doesn't interact (eats_click) but the Use
##   button does, a minigame shows only the Exit button, and a notch (safe
##   area) moves the buttons and the HUD clear of it.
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

func _finger(index: int, at: Vector2, pressed: bool) -> InputEventScreenTouch:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.pressed = pressed
	t.position = at
	return t

func _run() -> void:
	var tc := root.get_node("TouchControls")
	var ui := root.get_node("UiManager")
	var pm := root.get_node("PlayerManager")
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

	tc._touch_drag(0, start + Vector2(0, -r * 2.0), Vector2.ZERO)
	await process_frame
	_check(_walk().y < -0.95, "a full push walks at full speed (got %s)" % _walk())
	_check(not Input.is_action_pressed("sprint"), "pushing to the edge doesn't run (Run is a button)")

	tc._touch_drag(0, start + Vector2(r * 3.0, -r * 2.0), Vector2.ZERO)
	await process_frame
	_check(_walk().x > 0.9, "sideways at the edge strafes (got %s)" % _walk())

	tc._touch_up(0, start)
	await process_frame
	_check(_walk() == Vector2.ZERO, "letting go stops (got %s)" % _walk())
	_check(tc._move_finger == -1, "letting go frees the stick")

	var lean: Vector2 = tc._center(tc._element("lean_left"))
	tc._touch_down(1, lean)
	_check(tc._move_finger == -1, "a button in the left area doesn't start the stick")
	await process_frame
	_check(Input.is_action_pressed("lean_left"), "the lean button still presses")
	tc._touch_up(1, lean)

	# Run: a switch. Hold-to-run setting: sprint held while it's on.
	var was_hold: Variant = pm.Hold_Shift
	pm.Hold_Shift = true
	var run_at: Vector2 = tc._center(tc._element("sprint"))
	tc._touch_down(2, run_at)
	tc._touch_up(2, run_at)
	await process_frame
	_check(Input.is_action_pressed("sprint") and tc._running(), "tapping Run switches running on")
	tc._touch_down(2, run_at)
	tc._touch_up(2, run_at)
	await process_frame
	_check(not Input.is_action_pressed("sprint") and not tc._running(), "tapping Run again switches it off")
	pm.Hold_Shift = was_hold

	# The phone's mouse click from a finger on the controls isn't a click.
	var settings := root.get_node("SettingsManager")
	var was_setting: Variant = settings.get_value("controls/touch")
	settings.set_value("controls/touch", 1)
	tc.visible = true
	tc._input(_finger(0, start, true))
	_check(tc.eats_click(), "a finger on the move stick doesn't count as a click")
	tc._input(_finger(0, start, false))
	for i in 4:
		await physics_frame
	_check(not tc.eats_click(), "clicks count again once it's lifted")
	var use_at: Vector2 = tc._center(tc._element("interact"))
	tc.visible = true   # (no player here, so _process keeps hiding it)
	tc._input(_finger(0, use_at, true))
	_check(not tc.eats_click(), "the Use button's own Interact press still counts")
	_check(Input.is_action_pressed("Interact") or tc._held.get("Interact", 0) == 1, "the Use button presses Interact")
	tc._input(_finger(0, use_at, false))
	await process_frame

	# A minigame: only the Exit button (Esc).
	tc._solo = true
	_check(tc._element_at(tc._center(tc._element("look"))) == "", "in a minigame the other buttons are gone")
	_check(tc._element_at(tc._center(tc._element("pause"))) == "pause", "in a minigame the Exit button is there")
	tc._solo = false

	# Grabbed: a tap anywhere is one F press for the struggle.
	pm.grabbed = true
	tc.clear_mash()
	for i in 3:
		tc._input(_finger(i, size * 0.5, true))
	var got := 0
	while tc.take_mash():
		got += 1
	_check(got == 3, "three taps while grabbed are three presses (got %d)" % got)
	pm.grabbed = false
	settings.set_value("controls/touch", was_setting)

	# A notch: 7% off each side, 5% off the bottom (an iPhone on its side).
	var pause_before: Vector2 = tc._center(tc._element("pause"))
	var stamina: Control = ui._stamina_bar
	var stamina_x := stamina.offset_left
	ui.test_insets = Vector4(0.07, 0.0, 0.07, 0.05)
	ui._safe_poll = 0.0
	for i in 3:
		await process_frame
	var view: Vector2 = root.get_visible_rect().size
	var safe: Rect2 = ui.safe_rect
	_check(absf(safe.position.x - view.x * 0.07) < 1.0 and absf(safe.end.y - view.y * 0.95) < 1.0, "safe rect follows the insets (got %s of %s)" % [safe, view])
	var pause_after: Vector2 = tc._center(tc._element("pause"))
	var pr: float = tc._radius(tc._element("pause"))
	_check(pause_after.x + pr <= safe.end.x + 0.5 and pause_after.x < pause_before.x, "the pause button moves in clear of the notch (%s -> %s)" % [pause_before, pause_after])
	_check(absf(stamina.offset_left - (stamina_x + view.x * 0.07)) < 1.0, "the HUD moves in clear of the notch (%s -> %s)" % [stamina_x, stamina.offset_left])
	var journal := root.get_node("Journal")
	var dim: Control = journal._root.get_child(0)
	var margin: Control = journal._root.get_child(1)
	_check(dim.get_rect().size.is_equal_approx(view), "the journal's dim still covers the whole screen")
	_check(absf(margin.offset_left - safe.position.x) < 1.0 and absf(margin.offset_bottom + view.y * 0.05) < 1.0, "the journal sits inside the safe rect (%s %s)" % [margin.offset_left, margin.offset_bottom])
	ui.test_insets = Vector4.ZERO
	ui._safe_poll = 0.0
	for i in 3:
		await process_frame
	_check(absf(stamina.offset_left - stamina_x) < 0.01, "no notch: the HUD goes back")
	_check(tc._center(tc._element("pause")).is_equal_approx(pause_before), "no notch: the buttons go back")

	print("touch controls: %s" % ("all passed" if _failed == 0 else "%d failed" % _failed))
	root.get_node("GameState").quit_game(1 if _failed else 0)
