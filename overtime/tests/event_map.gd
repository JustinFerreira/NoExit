## No Exit
## Overtime Studios
## Test: event map (dev pause menu)
## - Every event on a deck is in exactly one dot and dots don't overlap; the
##   Find list and the tier buttons narrow them down; a dot with several kinds
##   opens a list (legendaries first), and picking from it goes to that event.
## - Run: godot --headless --path . -s tests/event_map.gd

extends SceneTree

var fails := 0

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(what: String, ok: bool) -> void:
	print("%s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		fails += 1

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _click(dev: Node, at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var c := InputEventMouseButton.new()
	c.button_index = button
	c.pressed = true
	c.position = at
	dev._on_map_input(c)

func _count(dev: Node) -> int:
	var n := 0
	for s: Variant in dev._stacks:
		n += s.events.size()
	return n

func _run() -> void:
	var pm := root.get_node("PlayerManager")
	pm.OpeningCutscene = false
	pm.Loop0 = false
	pm.DevMode = true
	var rogue := root.get_node("RogueRun")
	rogue.active = true
	rogue.round_number = 5
	change_scene_to_file("res://Levels/Fitted/ParkingGarage_Fitted.tscn")
	await _wait(200)
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	var dev: Node = null
	for n in root.find_children("*", "", true, false):
		if n.get_script() and n.get_script().resource_path.ends_with("DevPages.gd"):
			dev = n
	dev.menu.pause()
	dev.show_page(dev.titles.find("Event Map"))
	await _wait(30)
	dev._collect_map()
	dev._map_deck = 1
	dev._update_stacks()

	var on_deck: Array = dev._map_events.filter(func(e: Variant) -> bool: return e.deck == 1)
	_check("all %d events on the deck are in the %d dots" % [on_deck.size(), dev._stacks.size()], _count(dev) == on_deck.size() and not on_deck.is_empty())
	var apart := true
	for a: Variant in dev._stacks:
		for b: Variant in dev._stacks:
			apart = apart and (a == b or a.at.distance_to(b.at) >= dev.STACK_DIST)
	_check("dots don't overlap", apart)

	dev._show_tier[0] = false
	dev._update_stacks()
	_check("common hidden", _count(dev) == on_deck.filter(func(e: Variant) -> bool: return e.ev.tier > 0).size())
	dev._show_tier[0] = true
	dev._find_kind = on_deck[0].ev.get_kind()
	dev._update_stacks()
	_check("Find shows only that kind", _count(dev) == on_deck.filter(func(e: Variant) -> bool: return e.ev.get_kind() == dev._find_kind).size())
	dev._find_kind = ""
	dev._update_stacks()

	var mixed: Variant = null
	for s: Variant in dev._stacks:
		if dev._kinds_in(s).size() > 1 and dev._item_at(s.at) == null:
			mixed = s
	var kinds: Array = dev._kinds_in(mixed)
	var sorted := true
	for i in range(1, kinds.size()):
		sorted = sorted and kinds[i - 1][1] >= kinds[i][1]
	_check("rarest kinds come first", sorted)
	_click(dev, mixed.at, MOUSE_BUTTON_WHEEL_DOWN)
	_check("the wheel does nothing", dev._picker == null)
	_click(dev, mixed.at)
	_check("a mixed dot opens the list", dev._picker != null)
	_click(dev, Vector2.ZERO)
	_check("a click beside it closes it", dev._picker == null)
	_click(dev, mixed.at)
	var target: Dictionary = dev._best_of(kinds[-1][2])
	dev._pick(target, false)
	await _wait(5)
	var p: Vector3 = pm.player.global_position
	_check("'just go' goes there", Vector2(p.x - target.pos.x, p.z - target.pos.z).length() < 8.0 and dev._picker == null)
	_check("... without setting it off", not target.ev.fired)

	print("event_map: %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	quit(fails)
