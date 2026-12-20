## No Exit
## Overtime Studios
## Save slots test
## - Checks SaveManager: the old rogue save moves into slot 1, slots stay
##   apart, a broken save falls back to its backup, a newer version's save is
##   left alone, what comes back is what was saved, and time played is kept
##   per slot.
## - Uses its own folder (user://save_test), never the real slots.
## - Run from the overtime folder:
##     godot --headless -s tests/save_slots.gd
##   Prints each failure; exits 1 if any failed, 0 if all passed.

extends SceneTree

const DIR := "user://save_test"

var _failed := 0

func _initialize() -> void:
	# autoloads aren't ready until the first frame
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)

func _clear() -> void:
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))

func _break(file: String) -> void:
	FileAccess.open(DIR.path_join(file), FileAccess.WRITE).store_string("[save]\nversion=")

func _run() -> void:
	var sm := root.get_node("SaveManager")
	var gs := root.get_node("GameState")
	var pm := root.get_node("PlayerManager")
	var rr := root.get_node("RogueRun")
	var settings := root.get_node("SettingsManager")
	DirAccess.make_dir_absolute(DIR)
	_clear()
	sm.dir = DIR

	# what was saved before there were slots
	var old := ConfigFile.new()
	old.set_value("rogue", "best_rounds", 6)
	old.set_value("unlocks", "flashlight", true)
	old.save(DIR.path_join("rogue.cfg"))
	var before := FileAccess.get_file_as_string(DIR.path_join("rogue.cfg"))
	settings.Loop0Pass = true
	sm.setup()
	rr.load_profile()
	_check(sm.slot == 1 and rr.best_rounds == 6 and rr.has_flashlight, "the old rogue save should be in slot 1")
	_check(sm.can_continue(1, "story") and sm.read(1).story.loop == 1, "an unlocked Loop 1 should be a story in slot 1")
	_check(FileAccess.get_file_as_string(DIR.path_join("rogue.cfg")) == before, "rogue.cfg should be left as it was")

	# slots stay apart
	sm.use_slot(2)
	_check(rr.best_rounds == 0 and not rr.has_flashlight, "slot 2 should start empty")
	rr.best_rounds = 3
	rr._save_profile()
	_check(sm.read(1).rogue.best_rounds == 6 and sm.read(2).rogue.best_rounds == 3, "each slot keeps its own best run")
	sm.setup()
	_check(sm.slot == 2, "the slot played last should be picked at the start")

	# a broken or missing save falls back to the backup
	rr.best_rounds = 4
	rr._save_profile()
	_break("slot_2.cfg")
	_check(sm.read(2).get("rogue", {}).get("best_rounds") == 3, "a broken save should load its backup")
	rr.best_rounds = 5
	rr._save_profile()
	_check(sm.read(2).rogue.best_rounds == 5, "saving over a broken save should work")
	_break("slot_2.cfg")
	_check(sm.read(2).get("rogue", {}).get("best_rounds") == 3, "a broken save shouldn't replace the good backup")

	# a save from a newer version of the game
	var newer := ConfigFile.new()
	newer.set_value("save", "version", sm.VERSION + 1)
	newer.set_value("save", "rogue", {"best_rounds": 99})
	newer.save(DIR.path_join("slot_3.cfg"))
	sm.use_slot(3)
	rr.best_rounds = 1
	rr._save_profile()
	_check(sm.read(3).rogue.best_rounds == 99, "a newer version's save should be left alone")

	# what's put back is what was saved, and later play doesn't change it
	var game := {"deaths": 2, "notes": ["a"], "flags": {"got_keys": true}, "collected": {"x": "picked_up"},
			"inventory": [{"name": "Battery"}], "equipped": "Battery", "coins": 7, "shields": 1}
	sm.slot = 1
	sm._put("story", game)
	sm.restore(sm.read(1).story)
	_check(gs.deaths == 2 and gs.has_flag("got_keys") and gs.is_collected("x") and gs._found_notes == ["a"], "progress should come back")
	_check(pm.coins == 7 and pm.shields == 1 and pm.EquippedItem == "Battery" and pm.Inventory[0].name == "Battery", "the player's things should come back")

	# dying ends the run but keeps the best; a finished story can't be continued
	sm.saving = true
	sm._put("rogue", {"best_rounds": 6, "run": {"round": 2}})
	_check(sm.can_continue(1, "rogue"), "a saved run can be continued")
	sm.forget_run()
	_check(not sm.can_continue(1, "rogue") and sm.read(1).rogue.best_rounds == 6, "dying clears the run, not the best")
	sm.finish_story()
	_check(not sm.can_continue(1, "story") and sm.read(1).story.finished, "a finished story can't be continued")

	# time played is kept per slot
	sm.use_slot(1)
	sm.played += 3725.0
	sm._put("story", {"loop": 1})
	sm.use_slot(2)
	_check(sm.played < 1.0, "each slot keeps its own time played")
	sm.use_slot(1)
	_check(sm.played >= 3725.0, "time played should come back")

	_clear()
	DirAccess.remove_absolute(DIR)
	print("save slots: %s" % ("all passed" if _failed == 0 else "%d failed" % _failed))
	root.get_node("GameState").quit_game(1 if _failed else 0)
