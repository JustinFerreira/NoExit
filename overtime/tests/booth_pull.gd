## No Exit
## Overtime Studios
## Toll booth grab test
## - A player caught inside the toll booth is pulled out through its door, with
##   the enemy in front of them, and stays out there; and TollBooth.is_inside is
##   only true between its walls.
## - Run from the overtime folder:
##     godot --headless -s tests/booth_pull.gd
##   Prints each failure; exits 1 if any failed, 0 if all passed. Add
##   `-- <folder>` (and drop --headless) to save pictures of the grab there.

extends SceneTree

var _failed := 0

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)

func _shot(n: int, k: int) -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%d_%02d.png" % [args[0], n, k])

func _run() -> void:
	var rr := root.get_node("RogueRun")
	var pm := root.get_node("PlayerManager")
	rr.active = true
	rr.round_number = 1
	pm.OpeningCutscene = false
	pm.Loop0 = false
	change_scene_to_file("res://Levels/Fitted/ParkingGarage_Fitted.tscn")
	for i in 400:
		await process_frame
	var p: Variant = pm.player
	var booth := get_first_node_in_group("toll_booth")
	var enemy: Node3D = null
	for e: Node3D in get_nodes_in_group("enemy"):
		if e.has_method("_pull_out_of_booth") and e.can_kill_player:
			enemy = e
	_check(p != null and booth != null and enemy != null, "garage has a player, a booth and an enemy")
	if _failed == 0:
		for spot: Vector3 in booth.hub_points():
			_check(booth.is_inside(spot), "item spot %s is inside" % spot)
		_check(not booth.is_inside(booth.global_transform * booth.outside_spot), "outside the door is outside")
		_check(not booth.is_inside(booth.global_transform * Vector3(400.0, 0.0, -100.0)), "past the far wall is outside")
		_check(not booth.is_inside(booth.global_transform * Vector3(0.0, 500.0, -100.0)), "the floor above is outside")
		# caught from behind, from the far side and from the door's side
		var n := 0
		for from: Vector3 in [Vector3(220.0, 0.0, -100.0), Vector3(0.0, 0.0, -400.0), Vector3(-250.0, 0.0, -93.0)]:
			pm.dying = false
			pm.grabbed = false
			pm.cutscene = false
			pm.InAnimation = false
			pm.MinigameMode = false
			pm.shields = 0
			pm._shield_grace_until = 0
			pm.health = pm.MAX_HEALTH
			enemy.killing = false
			enemy.holding = false
			# moved before it wakes: else it grabs them where they stand, out here
			p.global_position = booth.global_transform * booth.hub_spots[n]
			enemy.global_position = booth.global_transform * from
			if enemy.is_stunned():
				enemy._stun_left = 0.01   # wakes up now
				for i in 5:
					await physics_frame
			for i in 10:
				await physics_frame
			_check(booth.is_inside(p.global_position), "case %d: starts inside" % n)
			enemy._dragging_out = true
			enemy.kill()
			_check(enemy.killing, "case %d: the grab starts" % n)
			for k in 12:
				await create_timer(0.12).timeout
				await process_frame
				_shot(n, k)
			_check(not booth.is_inside(p.global_position), "case %d: pulled out" % n)
			var door_out: Vector3 = booth.global_transform * booth.outside_spot
			_check(Vector2(p.global_position.x - door_out.x, p.global_position.z - door_out.z).length() < 0.5, "case %d: stands outside the door" % n)
			_check(absf(p.global_position.y - door_out.y) < 0.6, "case %d: on the ground (%.2f off)" % [n, p.global_position.y - door_out.y])
			_check(not booth.is_inside(enemy.global_position), "case %d: the enemy is outside too" % n)
			var to: Vector3 = enemy.global_position - p.global_position
			to.y = 0.0
			var look: Vector3 = -p.CAMERA.global_basis.z
			look.y = 0.0
			_check(to.normalized().dot(look.normalized()) > 0.95, "case %d: looking at it" % n)
			print("case %d: %s gap %.2f, player %s" % [n, enemy.name, to.length(), p.global_position])
			# let this grab run out (they break free) before the next
			for i in 600:
				if not pm.dying:
					break
				root.get_node("TouchControls")._mash_taps = 1
				await process_frame
			_check(not pm.dying, "case %d: broke free" % n)
			for i in 30:
				await process_frame
			_check(not booth.is_inside(p.global_position), "case %d: still out after breaking free" % n)
			n += 1
	print("booth pull: " + ("OK" if _failed == 0 else "%d FAILED" % _failed))
	root.get_node("GameState").quit_game(1 if _failed else 0)
