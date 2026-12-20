## No Exit
## Overtime Studios
## Blood Writing Event (COMMON - see GarageEvent)
## - Words in blood turn up on a wall near the player that they AREN'T
##   looking at (off their screen, a real wall - flat and big enough, not a
##   car or a pillar): RUN, HE'S WATCHING, TURN AROUND... (MESSAGES), with
##   drips running down from the letters.
## - Once the player has looked at it (close enough to read - READ_RANGE) and
##   looks away, it's gone, like the disappearing killer (VanishWhenUnseen).
##   Never read, it goes after a couple of minutes.
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const EventDecals = preload("res://Scripts/Events/EventDecals.gd")
const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const FONT := preload("res://Assets/Fonts/Courier New Bold.ttf")

const MESSAGES := ["RUN", "HE'S WATCHING", "TURN AROUND", "DON'T LOOK BACK", "IT SEES ALL", "YOU CAN'T HIDE", "NO EXIT", "CLOCK OUT"]
const BLOOD := Color(0.55, 0.03, 0.02)
## How far off the wall can be (garage units) - near ones tried first (in
## the fog much past 12 it can't be read).
const WALL_RANGE := Vector2(3.5, 20.0)
const WALL_NEAR := 10.0
## Degrees off where the player's looking the wall must be (out of view).
const OFF_VIEW := 70.0
## The writing's widest (units) and its middle's height above the floor.
const MAX_WIDTH := 5.5
const HEIGHT := 2.7
## Close enough to read it: seeing it from further doesn't count.
const READ_RANGE := 18.0

func _init() -> void:
	tier = Tier.COMMON
	kind = "blood_writing"
	kind_cooldown = 140.0
	weight = 0.9

## The wall can_fire found (used by _fire, a frame later).
var _wall := {}

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	_wall = find_wall(get_tree())
	return not _wall.is_empty()

func _fire() -> void:
	var wall := _wall if not _wall.is_empty() else find_wall(get_tree())
	if wall.is_empty() and dev_fired:
		wall = find_wall(get_tree(), true)   # set off from the dev map: anywhere near (the player's turned to it)
	_wall = {}
	if wall.is_empty() or get_tree().current_scene == null:
		return
	var text: String = MESSAGES.pick_random()
	var w := make_writing(text)
	get_tree().current_scene.add_child(w)
	var n: Vector3 = wall.normal
	w.global_position = wall.position + n * 0.03
	w.global_basis = Basis.looking_at(-n)   # +Z out of the wall
	w.rotate_object_local(Vector3.FORWARD, deg_to_rad(randf_range(-6.0, 6.0)))
	var watch := VanishWhenUnseen.new()
	var half: float = w.get_meta("half_width", 1.0)
	watch.points = [Vector3(0, 0, 0.1), Vector3(-half * 0.8, 0, 0.1), Vector3(half * 0.8, 0, 0.1)]
	watch.max_range = READ_RANGE
	watch.edge = 0.12
	watch.give_up = 150.0
	w.add_child(watch)
	dev_spot = w.global_position
	GameLog.event("EVENT", "blood writing \"%s\" %.0f m off" % [text, wall.position.distance_to(PlayerManager.player.global_position)])

## A wall near the player, off their screen: {position, normal} ({} = none).
## `dev`: any direction, further, seen or not (set off from the Event Map).
## Flat for MAX_WIDTH across and a good way up (so not a car or a pillar).
static func find_wall(tree: SceneTree, dev := false) -> Dictionary:
	var p: Variant = PlayerManager.player
	var cam := VanishWhenUnseen.view_camera(tree)
	if not is_instance_valid(p) or cam == null:
		return {}
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var fwd: Vector3 = -cam.global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return {}
	fwd = fwd.normalized()
	var eye: Vector3 = p.global_position + Vector3.UP * HEIGHT
	var ex: Array[RID] = [p.get_rid()]
	var tries := 240 if dev else 48
	for i in tries:
		var off := randf_range(0.0 if dev else deg_to_rad(OFF_VIEW), PI) * (1.0 if randf() < 0.5 else -1.0)
		var dir := fwd.rotated(Vector3.UP, off)
		var reach := lerpf(WALL_NEAR, 40.0 if dev else WALL_RANGE.y, float(i) / float(tries - 1))
		var hit := _ray(space, eye, eye + dir * reach, ex)
		if hit.is_empty() or not (hit.collider is StaticBody3D):
			continue
		var n: Vector3 = hit.normal
		if absf(n.y) > 0.2 or eye.distance_to(hit.position) < WALL_RANGE.x:
			continue
		n.y = 0.0
		n = n.normalized()
		if n.dot(-dir) < (0.2 if dev else 0.45):
			continue   # side-on to the player: hard to read
		var at: Vector3 = hit.position
		var side := n.cross(Vector3.UP).normalized()
		# the same flat wall across the writing, and up above it
		var flat := true
		for o: Variant in [side * MAX_WIDTH * 0.55, -side * MAX_WIDTH * 0.55, Vector3.UP * 1.3, Vector3.DOWN * 1.2]:
			var probe: Vector3 = at + o + n * 0.6
			var h := _ray(space, probe, probe - n * 1.2, ex)
			if h.is_empty() or (h.normal as Vector3).dot(n) < 0.95 or absf((h.position - at).dot(n)) > 0.08:
				flat = false
				break
		if not flat:
			continue
		# out of view now - the middle and both ends
		var seen := false
		for o: Variant in [Vector3.ZERO, side * MAX_WIDTH * 0.5, -side * MAX_WIDTH * 0.5]:
			if VanishWhenUnseen.can_see(tree, at + o + n * 0.1):
				seen = true
				break
		if seen and not dev:
			continue
		return {"position": at, "normal": n}
	return {}

static func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 0xFFFFFFFF, ex)
	q.collide_with_areas = false
	return space.intersect_ray(q)

## The words, with blood running down from them (faces +Z).
static func make_writing(text: String) -> Node3D:
	var root := Node3D.new()
	root.name = "BloodWriting"
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font = FONT
	lbl.font_size = 128
	lbl.outline_size = 0
	lbl.modulate = BLOOD
	lbl.shaded = false   # (readable in the dark - like it catches what light there is)
	lbl.double_sided = false
	lbl.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	var px: Vector2 = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 128)
	lbl.pixel_size = minf(0.016, MAX_WIDTH / maxf(px.x, 1.0))
	root.add_child(lbl)
	var half := px.x * lbl.pixel_size * 0.5
	var letter_h := px.y * lbl.pixel_size * 0.5
	root.set_meta("half_width", half)
	# drips
	var mat := EventDecals.wet_material(null, BLOOD)
	for i in randi_range(4, 8):
		var drip := randf_range(0.15, 0.9)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.025, 0.05), drip, 0.01)
		mi.mesh = bm
		mi.material_override = mat
		root.add_child(mi)
		mi.position = Vector3(randf_range(-half, half) * 0.95, -letter_h * 0.35 - drip * 0.5, 0.0)
	return root
