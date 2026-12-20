## No Exit
## Overtime Studios
## Story play-through test
## - Plays the story from New Game to the drive home by clicking what the
##   player would click (opening, Loop 0 office and garage, the killer, Loop 1
##   office and garage, hot-wire, gas, battery, steering wheel, main menu) and
##   fails if any step never happens.
## - Run from the overtime folder (it presses New Game, so point APPDATA at a
##   temp folder to keep your own settings):
##     godot --headless -s tests/story_playthrough.gd [-- <screenshot folder>]
##   Prints each step; exits 1 if it got stuck, 0 if it reached the end.

extends SceneTree

var pm: Node
var _shots := ""
var _n := 0

func _initialize() -> void:
	# autoloads aren't ready until the first frame
	process_frame.connect(_run, CONNECT_ONE_SHOT)

## Waits for something to become true; stuck = the test fails there.
func _until(what: String, ready: Callable, seconds := 60.0) -> void:
	var t0 := Time.get_ticks_msec()
	while not ready.call():
		if Time.get_ticks_msec() - t0 > seconds * 1000.0:
			printerr("FAIL: stuck waiting for: " + what)
			await _shot("stuck")
			quit(1)
			await create_timer(99.0).timeout
		# a line that waits for a click gets one
		if pm.multiDialog and not _talking:
			_click_on()
		await process_frame
	print("ok  %5.1fs  %s" % [(Time.get_ticks_msec() - t0) / 1000.0, what])
	await _shot(what)

var _talking := false
func _click_on() -> void:
	_talking = true
	await create_timer(0.4).timeout
	if pm.multiDialog:
		pm.NextDialog()
	_talking = false

func _shot(what: String) -> void:
	if _shots == "":
		return
	await create_timer(0.6).timeout
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [_shots, _n, what.validate_filename().replace(" ", "_")])
	_n += 1

## The thing in the level run by this script.
func _thing(script: String) -> Node:
	for n in current_scene.find_children("*", "", true, false):
		if n.get_script() and n.get_script().resource_path.get_file() == script:
			return n
	printerr("FAIL: nothing runs %s in %s" % [script, current_scene.name])
	quit(1)
	return null

func _click(script: String) -> void:
	_thing(script).interact(pm.player)

## Picks something up the way the player does: look at it, click it away.
func _pick_up(script: String) -> void:
	_click(script)
	await _until("looking at " + script, func() -> bool: return pm.examining)
	await create_timer(1.5).timeout
	pm.EndFocus()
	await _until("picked up " + script, func() -> bool: return not pm.examining and pm.ExamingItem == null)

func _in_level(part: String) -> bool:
	return current_scene != null and part in current_scene.scene_file_path \
		and not root.get_node("GameState").is_changing_level() \
		and is_instance_valid(pm.player) and not pm.InAnimation and not pm.cutscene

func _stand_by(script: String, off: Vector3) -> void:
	pm.player.global_position = _thing(script).global_position + off

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_shots = args[0]
	pm = root.get_node("PlayerManager")
	AudioServer.set_bus_mute(0, true)
	pm.DevMode = false
	change_scene_to_file("res://Menus/MainMenu.tscn")
	await _until("main menu", func() -> bool: return current_scene and "MainMenu" in current_scene.scene_file_path)
	current_scene._on_new_game_btn_pressed()
	await _until("opening cutscene", func() -> bool: return current_scene and "OpeningCutscene" in current_scene.scene_file_path)

	await _until("Loop 0 office", func() -> bool: return pm.Loop0 and _in_level("Office_Fitted"), 120.0)
	await _pick_up("Box.gd")
	await _pick_up("CarKeys.gd")
	_click("ElevatorButton.gd")   # the janitor talks while the elevator comes, then the ride starts by itself
	await _until("janitor done", func() -> bool: return pm.talkToJanitor and not pm.InAnimation and not pm.multiDialog and not pm.janitor.is_interacting and not pm.janitor.is_walking_to_player, 120.0)
	_click("ElevatorButton.gd")   # nothing: the doors are open and the ride is on
	await _until("Loop 0 garage", func() -> bool: return _in_level("ParkingGarage_Fitted"), 120.0)

	await _get_in_car()
	_click("SteeringWheel.gd")
	await create_timer(1.0).timeout
	await _get_out()
	await _stand_at_hood()
	_click("Hood.gd")
	await _until("Loop 1 office", func() -> bool: return pm.Loop1 and _in_level("Office_Fitted"), 120.0)
	await _until("woken up", func() -> bool: return not pm.multiDialog and not pm.dialoging, 120.0)
	_click("ElevatorButton.gd")
	await create_timer(2.0).timeout
	if not pm.cutscene:
		await _until("janitor done again", func() -> bool: return not pm.InAnimation and not pm.multiDialog and not pm.janitor.is_interacting and not pm.janitor.is_walking_to_player, 120.0)
		_click("ElevatorButton.gd")
	await _until("Loop 1 garage", func() -> bool: return _in_level("ParkingGarage_Fitted"), 120.0)

	# (the killer is another test's job: here it must not end the run)
	for e in get_nodes_in_group("enemy"):
		e.can_kill_player = false
	_click("ParkingGarageElevatorOutsideButton.gd")   # nothing: you've just come down
	await _get_in_car()
	_click("SteeringWheel.gd")
	await _until("hot-wire open", func() -> bool: return pm.minigameOne)
	await _hot_wire()
	await _until("hot-wired", func() -> bool: return pm.minigameOnePassed)
	await _get_out()

	await _pick_up("GasCanister.gd")
	await _pick_up("BatteryPickup.gd")
	_click("GasIntake.gd")
	await _until("gas open", func() -> bool: return pm.minigameTwo)
	var can := _thing("GasIntakeCanister.gd")
	await _until("gas filled", func() -> bool:
		# hold the can just above the target, as a good player would
		pm.actioning = can._spout().y < can.GasIntakeSweetSpot.global_position.y + 0.1
		return pm.minigameTwoPassed, 90.0)
	pm.actioning = false
	await create_timer(1.0).timeout
	await _stand_at_hood()
	_click("Hood.gd")
	await _until("battery open", func() -> bool: return pm.minigameThree and pm.PositiveWire.visible)
	await create_timer(2.0).timeout
	for wire: Node3D in [pm.PositiveWire, pm.NegativeWire]:
		wire.handle_collision(pm.Battery.get_node("PositiveBattery" if wire.positive else "NegativeBattery"))
	await _until("battery in", func() -> bool: return pm.minigameThreePassed)
	await create_timer(1.5).timeout
	await _get_in_car()
	_click("SteeringWheel.gd")
	await _until("driven home", func() -> bool: return current_scene and "MainMenu" in current_scene.scene_file_path)
	print("ALL PASSED")
	root.get_node("GameState").quit_game()

func _get_in_car() -> void:
	_stand_by("CarDoor.gd", Vector3(0, 0, 0))
	_click("CarDoor.gd")
	await _until("in the car", func() -> bool: return pm.player.Incar)
	await create_timer(0.5).timeout

## In front of the car, wherever it's parked this time.
func _stand_at_hood() -> void:
	var hood: Vector3 = _thing("Hood.gd").get_node("HoodCollisionShape3D").global_position
	var car: Vector3 = _thing("Hood.gd").get_node("../../Body").global_position
	var spot := hood + ((hood - car) * Vector3(1, 0, 1)).normalized() * 2.5
	pm.player.global_position = NavigationServer3D.map_get_closest_point(current_scene.get_world_3d().navigation_map, spot) + Vector3.UP * 0.6
	await create_timer(0.5).timeout

func _get_out() -> void:
	_click("CarDoor.gd")
	await _until("out of the car", func() -> bool: return not pm.player.Incar)

func _hot_wire() -> void:
	await create_timer(1.0).timeout
	var reds := get_nodes_in_group("hotwire").filter(func(w: Node) -> bool: return w.get_meta("color") == "red")
	reds[0].position = reds[1].position   # dragged right onto the other one
