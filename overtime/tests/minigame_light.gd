## No Exit
## Overtime Studios
## Test: minigame light
## - Only on during a minigame, and only while it's dark there; follows the
##   power going out and coming back; off once the minigame ends.
## - Run: godot --headless --path . -s tests/minigame_light.gd

extends SceneTree

var fails := 0

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _find(from: Node, script: String) -> Node:
	for n in from.find_children("*", "", true, false):
		if n.get_script() and n.get_script().resource_path.ends_with(script):
			return n
	return null

func _expect(what: String, on: bool) -> void:
	for i in 60:
		await process_frame
	var ok: bool = root.get_node("PlayerManager/MinigameLight").visible == on
	print("%s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		fails += 1

func _run() -> void:
	var rogue := root.get_node("RogueRun")
	var pm := root.get_node("PlayerManager")
	rogue.active = true
	rogue.round_number = 5
	rogue.problems.assign(["battery", "tire"])
	rogue.tire_fixed = false
	pm.OpeningCutscene = false
	pm.Loop0 = false
	change_scene_to_file("res://Levels/Fitted/ParkingGarage_Fitted.tscn")
	for i in 300:
		await process_frame
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await _expect("off while walking around", false)

	pm.AddToInventory("Spare Tire", 0.5, true)
	_find(current_scene, "FlatTire.gd")._on_interacted(null)
	await _expect("tire, ceiling lights on: off", false)
	var blackout := load("res://Scripts/Environment/GarageBlackout.gd")
	blackout.start(current_scene)
	await _expect("tire, power goes out: on", true)
	var b: Variant = blackout.of(self)
	for d in b.decks.size():
		b.restore_deck(d)
	await _expect("tire, power comes back: off", false)
	for d in b.decks.size():
		b.cut_deck(d)
	await _expect("tire, power out again: on", true)
	_find(root, "TireGame.gd")._close(false)
	await _expect("tire closed in the dark: off", false)

	for d in b.decks.size():
		b.restore_deck(d)
	pm.InAnimation = false
	pm.multiDialog = false
	_find(current_scene, "/Hood.gd")._on_interacted(null)
	await _expect("battery, under the hood: on", true)
	pm.leave_battery_game()
	await _expect("battery closed: off", false)
	print("%d failed" % fails)
	quit(1 if fails else 0)
