## No Exit
## Overtime Studios
## Level change cover test
## - Rides the elevator to the garage at a slow phone's frame rate: control
##   must not come back while the level change's frozen picture is still up
##   (the player walked about without seeing anything), and pausing during
##   the change must not leave that picture stuck on the screen.
## - Run from the overtime folder:
##     godot --headless -s tests/level_change_cover.gd
##   Prints each failure; exits 1 if any failed, 0 if all passed.

extends SceneTree

const GARAGE := "res://Levels/Fitted/ParkingGarage_Fitted.tscn"
var _failed := 0

func _initialize() -> void:
	# autoloads aren't ready until the first frame
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)

func _run() -> void:
	var gs := root.get_node("GameState")
	var pm := root.get_node("PlayerManager")
	Engine.max_fps = 8   # never quick enough to count as smooth
	for pausing: bool in [false, true]:
		pm.set_cutscene(true, 45.0)
		gs.change_level(GARAGE, "ElevatorSpawn")
		var early := false
		while gs.is_changing_level():
			early = early or not pm.cutscene
			if pausing and current_scene:
				paused = true
			await process_frame
		_check(not early, "control came back behind the frozen picture")
		await create_timer(1.0).timeout
		_check(not gs._cover.visible, "the frozen picture is still up (paused: %s)" % pausing)
		paused = false
		await create_timer(5.0).timeout
		_check(not pm.cutscene, "control never came back (paused: %s)" % pausing)
	print("level change cover: %s" % ("%d FAILED" % _failed if _failed else "all passed"))
	root.get_node("GameState").quit_game(1 if _failed else 0)
