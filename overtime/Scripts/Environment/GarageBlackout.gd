## No Exit
## Overtime Studios
## Garage Blackout
## - A rogue round where the garage starts with the power out
##   (RogueRun.blackout): every ceiling light off (marked "broken" too, so
##   the flicker / break events leave them alone) and their buzz stopped.
## - POWER_BOXES power boxes (PowerBox.gd) go on walls and pillars around the
##   garage, on different decks. Each one brings the lights back on one deck:
##   sometimes its own deck, otherwise another dark one (picked when it's
##   first thrown; throwing it again after a breaker cut it relights the same
##   deck).
## - The breaker (Breaker.gd) walks to a lit deck's box and cuts it again
##   (cut_deck), so the shade can move there again.
## - is_lit(point) says whether a point is in light - a powered ceiling light
##   or the player's flashlight beam (the shade only moves when it isn't).
## - start(level) is called by RogueRun.setup_garage.

extends Node

const POWER_BOX := preload("res://Scripts/Environment/PowerBox.gd")
const POWER_BOXES := 3
## A box relights its own deck this often (else another dark deck).
const OWN_DECK_CHANCE := 0.5
## Boxes this far from the player's start, at least (garage units).
const BOX_FROM_START := 10.0

## [{y, name, lights: [Node3D]}], bottom deck first.
var decks: Array = []
var boxes: Array[Node3D] = []

static func of(tree: SceneTree) -> Node:
	return tree.current_scene.get_node_or_null("Blackout") if tree.current_scene else null

## Puts the garage in the dark and the power boxes round it.
static func start(level: Node3D) -> Node:
	var b := new()
	b.name = "Blackout"
	level.add_child(b)
	b._find_decks(level)
	for d in b.decks.size():
		b._set_deck_power(d, false)
	b._place_boxes(level)
	GameLog.event("ROUND", "blackout: %d decks dark, %d power boxes" % [b.decks.size(), b.boxes.size()])
	return b

## Dev (Event Map): turns the deck at height y's ceiling lights off or back
## on, and says whether they're on now. Outside a blackout round it first
## makes a Blackout with every deck lit (no power boxes).
static func dev_toggle_deck(level: Node3D, y: float) -> bool:
	var b: Variant = of(level.get_tree())
	if b == null:
		b = new()
		b.name = "Blackout"
		level.add_child(b)
		b._find_decks(level)
		for deck: Dictionary in b.decks:
			deck.lit = true
	var d: int = b.deck_at(y)
	if b.deck_lit(d):
		b.cut_deck(d)
	else:
		b.restore_deck(d)
	return b.deck_lit(d)

## Dev: are the deck at height y's lights on? (no Blackout = all on)
static func dev_deck_lit(tree: SceneTree, y: float) -> bool:
	var b: Variant = of(tree)
	return b == null or b.deck_lit(b.deck_at(y))

## The decks (the "Cars" holder's CarsF1..) and which lights are over each.
func _find_decks(level: Node3D) -> void:
	var cars := level.find_child("Cars", true, false)
	if cars:
		for c in cars.get_children():
			if c is Node3D:
				decks.append({"y": (c as Node3D).global_position.y, "name": str(c.name), "lights": []})
	decks.sort_custom(func(a: Variant, b: Variant) -> bool: return a.y < b.y)
	if decks.is_empty():
		decks.append({"y": -INF, "name": "all", "lights": []})
	var space := level.get_world_3d().direct_space_state
	for light in level.get_tree().get_nodes_in_group("Lights"):
		if not (light is Node3D):
			continue
		# the floor straight below it (or a car roof - never as high as the next deck)
		var from: Vector3 = (light as Node3D).global_position + Vector3.DOWN * 0.3
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0))
		var floor_y: float = (hit.position as Vector3).y if hit else from.y - 5.0
		decks[deck_at(floor_y + 0.3)].lights.append(light)

## The deck a height is on (the highest deck floor at or below it).
func deck_at(y: float) -> int:
	var best := 0
	for i in decks.size():
		if decks[i].y <= y:
			best = i
	return best

## Is this deck's power on?
func deck_lit(d: int) -> bool:
	return d >= 0 and d < decks.size() and decks[d].get("lit", false)

func dark_decks() -> Array[int]:
	var out: Array[int] = []
	for i in decks.size():
		if not deck_lit(i):
			out.append(i)
	return out

## What the player calls a deck ("level 3").
func deck_name(d: int) -> String:
	return "level %d" % (d + 1)

func _set_deck_power(d: int, on: bool) -> void:
	decks[d].lit = on
	for light: Variant in decks[d].lights:
		if not is_instance_valid(light):
			continue
		if on:
			if not light.has_meta("no_power"):
				continue   # (broken by an event for good)
			light.remove_meta("no_power")
			light.remove_meta("broken")
		else:
			if light.has_meta("broken") and not light.has_meta("no_power"):
				continue
			light.set_meta("no_power", true)
			light.set_meta("broken", true)   # (the flicker / break events skip it)
		HelperManager.set_light_panel_lit(light, on)
		var buzz := light.get_node_or_null("BuzzingFluorescentLightSound") as AudioStreamPlayer3D
		if buzz:
			buzz.stream_paused = not on

## A power box was thrown: the power comes back on deck d.
func restore_deck(d: int) -> void:
	if deck_lit(d):
		return
	_set_deck_power(d, true)
	GameLog.event("EVENT", "power back on %s" % deck_name(d))

## The breaker cut deck d's power again.
func cut_deck(d: int) -> void:
	if not deck_lit(d):
		return
	_set_deck_power(d, false)
	GameLog.event("EVENT", "power cut on %s" % deck_name(d))

## Which deck a box brings back when it's first thrown: its own deck
## sometimes, otherwise another dark one (-1 = nothing left dark).
func pick_deck_for(box_deck: int) -> int:
	var dark := dark_decks()
	if dark.is_empty():
		return -1
	if dark.has(box_deck) and (randf() < OWN_DECK_CHANCE or dark.size() == 1):
		return box_deck
	dark.erase(box_deck)
	return dark.pick_random()

## Boxes on walls / pillars at random floor spots, each on a different deck.
func _place_boxes(level: Node3D) -> void:
	var region := level.find_children("*", "NavigationRegion3D", true, false)
	if region.is_empty():
		return
	var map: RID = (region[0] as NavigationRegion3D).get_navigation_map()
	var space := level.get_world_3d().direct_space_state
	var p: Variant = PlayerManager.player
	var start_at: Vector3 = p.global_position if is_instance_valid(p) else Vector3.INF
	var unit := 1.0
	if is_instance_valid(p) and is_instance_valid(p.CAMERA):
		unit = maxf((p.CAMERA.global_position.y - p.global_position.y) / 3.0, 0.01)
	var order: Array = range(decks.size())
	order.shuffle()
	for d: Variant in order:
		if boxes.size() >= POWER_BOXES:
			break
		var spot := _wall_spot(map, space, d, start_at, unit)
		if spot.is_empty():
			continue
		var box := StaticBody3D.new()
		box.name = "PowerBox%d" % (boxes.size() + 1)
		box.set_script(POWER_BOX)
		box.deck = d
		box.blackout = self
		level.add_child(box)
		box.global_transform = Transform3D(Basis.looking_at(-spot.normal), spot.pos)
		box.build(unit)
		boxes.append(box)

## A wall or pillar face at chest height near a random spot on deck d:
## {pos, normal}, or {} if none found.
func _wall_spot(map: RID, space: PhysicsDirectSpaceState3D, d: int, start_at: Vector3, unit: float) -> Dictionary:
	var top: float = decks[d + 1].y if d + 1 < decks.size() else INF
	for attempt in 120:
		var q := NavigationServer3D.map_get_random_point(map, 1, true)
		if q == Vector3.ZERO or deck_at(q.y + 0.3) != d or q.y > top - 0.5:
			continue
		if start_at != Vector3.INF and q.distance_to(start_at) < BOX_FROM_START * unit:
			continue
		if boxes.any(func(b: Variant) -> bool: return b.global_position.distance_to(q) < 20.0 * unit):
			continue
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * unit, q + Vector3.DOWN * 1.5 * unit))
		if floor_hit.is_empty():
			continue
		var chest: Vector3 = (floor_hit.position as Vector3) + Vector3.UP * 2.2 * unit
		var a0 := randf() * TAU
		for k in 8:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, a0 + k * TAU / 8.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + dir * 3.0 * unit))
			if hit.is_empty():
				continue
			var n: Vector3 = hit.normal
			if absf(n.y) > 0.1 or _is_car(hit.collider):
				continue
			var at := _visible_point(hit, chest, dir, unit)
			if at == Vector3.INF:
				continue
			# flat enough round it for the box (a pillar face, not its corner)
			var side := n.cross(Vector3.UP).normalized() * 0.35 * unit
			var ok := true
			for s: Variant in [side, -side]:
				var h2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest + s, chest + s + dir * 3.2 * unit))
				if h2.is_empty() or (h2.position as Vector3).distance_to((hit.position as Vector3) + s) > 0.1 * unit:
					ok = false
			if ok:
				return {"pos": at + n * 0.02, "normal": n}
	return {}

## Where the ray meets the hit collider's own visible mesh (the box goes
## there, flush), or INF when that's not close by: some colliders - the
## signs - sit far off their mesh, and a box on them floats in the open.
var _tri := {}
func _visible_point(hit: Dictionary, from: Vector3, dir: Vector3, unit: float) -> Vector3:
	if hit.collider is CSGShape3D:   # its collision is its mesh
		return hit.position if (hit.collider as CSGShape3D).is_visible_in_tree() else Vector3.INF
	var m := (hit.collider as Node).get_parent() as MeshInstance3D
	if not m or not m.mesh or not m.is_visible_in_tree():
		return Vector3.INF
	if not _tri.has(m.mesh):
		_tri[m.mesh] = m.mesh.generate_triangle_mesh()
	var tm: TriangleMesh = _tri[m.mesh]
	if not tm:
		return Vector3.INF
	var inv := m.global_transform.affine_inverse()
	var h := tm.intersect_ray(inv * from, (inv.basis * dir).normalized())
	if h.is_empty():
		return Vector3.INF
	var p := m.global_transform * (h.position as Vector3)
	return p if p.distance_to(hit.position) < 0.3 * unit else Vector3.INF

func _is_car(n: Object) -> bool:
	var at := n as Node
	while at:
		if at.name == "Cars" or at.name == "AlarmCars":
			return true
		at = at.get_parent()
	return false

## ---------------------------------------------------------------------
## Light at a point (the shade)
## ---------------------------------------------------------------------
## Is `point` in light right now: within reach of a powered ceiling light
## with nothing in between, or in the player's flashlight beam? (ceiling
## false: just the beam.)
static func is_lit(world: World3D, point: Vector3, exclude: Array[RID] = [], ceiling := true) -> bool:
	var space := world.direct_space_state
	var p: Variant = PlayerManager.player
	var ex: Array[RID] = exclude.duplicate()
	if is_instance_valid(p):
		ex.append(p.get_rid())
	# the flashlight
	if is_instance_valid(p) and "FLASHLIGHT" in p:
		var fl := p.FLASHLIGHT as SpotLight3D
		if fl and fl.is_visible_in_tree():
			var to := point - fl.global_position
			var dist := to.length()
			if dist < fl.spot_range and dist > 0.01:
				var ang := rad_to_deg((-fl.global_basis.z).normalized().angle_to(to / dist))
				if ang < fl.spot_angle and _clear(space, fl.global_position, point, ex):
					return true
	# the ceiling lights
	if not ceiling:
		return false
	for light: Node in Engine.get_main_loop().get_nodes_in_group("Lights"):
		var omni := (light as Node).get_node_or_null("OmniLight3D") as OmniLight3D
		if omni == null or not omni.is_visible_in_tree():
			continue
		if omni.global_position.distance_to(point) > omni.omni_range * omni.global_basis.get_scale().x * 0.85:   # (the lamps are scaled up)
			continue
		if _clear(space, omni.global_position, point, ex):
			return true
	return false

static func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, ex: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, ex)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	return hit.is_empty() or (hit.position as Vector3).distance_to(to) < 0.4
