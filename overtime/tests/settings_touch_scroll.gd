## No Exit
## Overtime Studios
## Settings touch scrolling test
## - A finger dragged up the GAME tab scrolls it (even starting on a slider,
##   which must not change), a fling keeps it going, a sideways drag on a
##   slider still moves it, and a tap still flips a checkbox.
## - Run from the overtime folder:
##     godot --headless -s tests/settings_touch_scroll.gd

extends SceneTree

var _failed := 0

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)

func _win(at: Vector2) -> Vector2:
	return root.get_final_transform() * at

func _touch(at: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.position = _win(at)
	t.pressed = pressed
	Input.parse_input_event(t)
	await process_frame

func _move(from: Vector2, to: Vector2, steps: int) -> void:
	for i in range(1, steps + 1):
		var d := InputEventScreenDrag.new()
		d.position = _win(from.lerp(to, float(i) / steps))
		d.relative = _win(from.lerp(to, float(i) / steps)) - _win(from.lerp(to, float(i - 1) / steps))
		Input.parse_input_event(d)
		await process_frame

func _run() -> void:
	var settings: Control = load("res://Menus/SettingsMenu.tscn").instantiate()
	root.add_child(settings)
	settings.visible = true
	var tabs: TabContainer = settings.tabs
	tabs.current_tab = tabs.get_node("GAME").get_index()
	for i in 3:
		await process_frame
	var scroll: ScrollContainer = settings._current_scroll()
	var sliders := scroll.find_children("*", "HSlider", true, false)
	var slider: HSlider = sliders[0]
	var before := slider.value
	var at := slider.get_global_rect().get_center()

	# Up from a slider: scrolls, slider unchanged.
	await _touch(at, true)
	await _move(at, at + Vector2(0, -120), 6)
	await _touch(at + Vector2(0, -120), false)
	var after_drag := scroll.scroll_vertical
	_check(after_drag > 60, "dragging up scrolls the list (scrolled %d)" % after_drag)
	_check(slider.value == before, "a scroll that starts on a slider doesn't change it")
	for i in 10:
		await process_frame
	_check(scroll.scroll_vertical > after_drag, "a fling keeps scrolling after letting go")

	# Back to the top, then sideways on the slider moves it.
	scroll.scroll_vertical = 0
	settings._scroll_pos = 0.0
	settings._fling = 0.0
	await process_frame
	at = slider.get_global_rect().get_center()
	await _touch(at, true)
	await _move(at, at + Vector2(-80, 0), 6)
	await _touch(at + Vector2(-80, 0), false)
	_check(slider.value < before, "a sideways drag still moves the slider (%s -> %s)" % [before, slider.value])

	# A tap flips a checkbox.
	var box: CheckBox = null
	for c in scroll.find_children("*", "CheckBox", true, false):
		if c.get_global_rect().intersects(scroll.get_global_rect().grow(-4)):
			box = c
			break
	if box:
		var was := box.button_pressed
		await _touch(box.get_global_rect().get_center(), true)
		await _touch(box.get_global_rect().get_center(), false)
		_check(box.button_pressed != was, "a tap still flips a checkbox")
		box.button_pressed = was
	else:
		_check(false, "found a checkbox on screen")

	print("settings touch scroll: %s" % ("all passed" if _failed == 0 else "%d failed" % _failed))
	root.get_node("GameState").quit_game(1 if _failed else 0)
