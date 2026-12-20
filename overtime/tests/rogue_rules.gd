## No Exit
## Overtime Studios
## Rogue rules test
## - Checks the rogue mode's grab, struggle and kill rules (RogueRun) so a
##   balance tweak can't quietly make round 1 grabs kill outright.
## - Run from the overtime folder:
##     godot --headless -s tests/rogue_rules.gd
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

func _run() -> void:
	var rr := root.get_node("RogueRun")
	var pm := root.get_node("PlayerManager")
	rr.active = true
	rr.grabs_this_round = 0
	rr.still_time = 0.0
	pm.health = pm.MAX_HEALTH

	# round 1: a grab only hurts, and is survivable from full health
	rr.round_number = 1
	_check(rr.grabs_hurt(), "round 1 grabs should hurt, not kill")
	_check(rr.grab_damage() < pm.MAX_HEALTH, "round 1 grab should leave the player alive")
	_check(rr.grab_survivable(), "round 1 grab from full health should be survivable")
	_check(rr.kill_allowed(), "round 1: a survivable grab is allowed")

	# lenient rounds: a grab that would finish them needs them trapped or still
	pm.health = 10.0
	_check(not rr.kill_allowed(), "round 1: a finishing grab on a moving player isn't allowed")
	rr.still_time = rr.still_limit() + 0.1
	_check(rr.kill_allowed(), "round 1: a player standing still too long can be caught")
	rr.still_time = 0.0
	pm.health = pm.MAX_HEALTH

	# from one_hit_round a grab kills outright
	rr.round_number = rr.one_hit_round
	_check(not rr.grabs_hurt(), "round %d grabs should kill outright" % rr.one_hit_round)

	# caps hold however far the run goes
	rr.round_number = 200
	rr.grabs_this_round = 20
	_check(rr.grab_damage() <= rr.grab_damage_cap, "grab damage over its cap")
	_check(rr.struggle_presses() <= rr.struggle_presses_max, "struggle presses over their max")
	_check(rr.struggle_time() >= rr.struggle_time_min, "struggle time under its min")
	_check(rr.killer_speed_scale() <= rr.killer_speed_max, "killer speed over its max")
	_check(rr.killer_follow_distance() >= 9.0, "killer follows closer than its reach")
	rr.grabs_this_round = 0

	# car problems: 1 in round 1, all 3 from round 5, never the same one twice
	for i in 50:
		_check(rr.roll_problems(1).size() == 1, "round 1 should have one problem")
		var five: Array = rr.roll_problems(5)
		_check(five.size() == 3, "round 5 should have all three problems")
		var seen := {}
		for p: Variant in five:
			seen[p] = true
		_check(seen.size() == five.size(), "a problem rolled twice")
		_check(rr.roll_hotwire() in ["", rr.HOTWIRE, rr.GATE_HOTWIRE], "odd hot-wire rolled")
	var chances := [rr.hotwire_chance, rr.hotwire_car_chance]
	rr.hotwire_chance = 0.0
	_check(rr.roll_hotwire() == "", "hot-wire rolled at 0% chance")
	rr.hotwire_chance = 1.0
	rr.hotwire_car_chance = 0.0
	_check(rr.roll_hotwire() == rr.GATE_HOTWIRE, "car hot-wire rolled at 0% car chance")
	rr.hotwire_car_chance = 1.0
	_check(rr.roll_hotwire() == rr.HOTWIRE, "gate hot-wire rolled at 100% car chance")
	rr.hotwire_chance = chances[0]
	rr.hotwire_car_chance = chances[1]

	rr.active = false
	pm.health = pm.MAX_HEALTH
	if _failed == 0:
		print("rogue rules: all passed")
	root.get_node("GameState").quit_game(1 if _failed > 0 else 0)
