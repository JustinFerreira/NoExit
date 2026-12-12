## No Exit
## Overtime Studios
## Extra Footprints Event (COMMON, but uncommon - low weight, long cooldown)
## - Behind the player, wet dark-red footprints appear along the way they just came
##   (PlayerTrail) - theirs. And a second set beside them, step for step,
##   that turns off a few steps back and walks away between the cars,
##   drying out as it goes. One soft wet step out there in the dark.
## - Laid where the player can't see right now; once they've seen them and
##   look away, they're gone (VanishWhenUnseen).
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const EventDecals = preload("res://Scripts/Events/EventDecals.gd")
const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const PlayerTrail = preload("res://Scripts/Events/PlayerTrail.gd")
const SOFT_STEP := preload("res://Assets/Audio/SFX/Footsteps/SoftStep2.wav")

## The prints start this far back along the trail from the player (units)...
const BEHIND := 3.0
## ...and run this far back from there.
const RUN := Vector2(9.0, 18.0)
## The other set turns off this far from where the prints start nearest the
## player, and walks this far away.
const TURN_BACK := 2.5
const WALK_OFF := Vector2(6.0, 10.0)
## A print (units - a shoe is about 0.28 m, the level 1.8x real).
const PRINT := Vector2(0.24, 0.55)
## Half a stride, and how far apart the two feet are.
const STEP := 0.8
const FEET := 0.17
## The other set walks this far to the side of the player's.
const BESIDE := 0.75
## (Unshaded - shaded prints vanish in the dark garage.)
const WET := Color(0.62, 0.05, 0.03)

func _init() -> void:
	tier = Tier.COMMON
	kind = "extra_footprints"
	kind_cooldown = 320.0
	weight = 0.35

## What can_fire found: {mine, theirs} (paths, used by _fire a frame later).
var _plan := {}

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	_plan = _find()
	return not _plan.is_empty()

func _find() -> Dictionary:
	var trail := PlayerTrail.current
	var p: Variant = PlayerManager.player
	if trail == null or not is_instance_valid(p):
		return {}
	var pts: PackedVector3Array = trail.points
	if pts.size() < 8:
		return {}
	# the stretch: from BEHIND back to BEHIND + RUN
	var end := -1
	for i in range(pts.size() - 1, -1, -1):
		if trail.length_from(i) >= BEHIND:
			end = i
			break
	if end < 2:
		return {}
	var start := end
	while start > 0 and trail.length_from(start) - trail.length_from(end) < RUN.y:
		start -= 1
	if trail.length_from(start) - trail.length_from(end) < RUN.x:
		return {}
	var mine := pts.slice(start, end + 1)
	for i in range(0, mine.size(), 2):
		if VanishWhenUnseen.can_see(get_tree(), mine[i] + Vector3.UP * 0.05, 45.0):
			return {}   # some of it's in view
	# where the other set turns off, and where it walks to
	var turn := mine.size() - 1
	var back := 0.0
	while turn > 1 and back < TURN_BACK:
		back += mine[turn].distance_to(mine[turn - 1])
		turn -= 1
	var along: Vector3 = mine[turn + 1] - mine[turn - 1]
	along.y = 0.0
	if along.length() < 0.01:
		return {}
	along = along.normalized()
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var map_rid: RID = p.get_world_3d().navigation_map
	for t in 8:
		var side := 1.0 if randf() < 0.5 else -1.0
		var away := along.rotated(Vector3.UP, side * randf_range(0.9, 1.4))
		var want: Vector3 = mine[turn] + away * randf_range(WALK_OFF.x, WALK_OFF.y)
		var to := NavigationServer3D.map_get_closest_point(map_rid, want)
		if to.distance_to(want) > 2.0 or absf(to.y - mine[turn].y) > 0.8:
			continue
		var q := PhysicsRayQueryParameters3D.create(mine[turn] + Vector3.UP * 0.4, to + Vector3.UP * 0.4, 0xFFFFFFFF, [p.get_rid()])
		q.collide_with_areas = false
		if not space.intersect_ray(q).is_empty():
			continue   # through a car or a wall
		if VanishWhenUnseen.can_see(get_tree(), to + Vector3.UP * 0.05, 45.0):
			continue
		# beside the player's, on the side it turns off to
		var beside := PackedVector3Array()
		for i in turn + 1:
			var dir: Vector3 = mine[mini(i + 1, mine.size() - 1)] - mine[maxi(i - 1, 0)]
			dir.y = 0.0
			var right := dir.normalized().cross(Vector3.UP)
			beside.append(mine[i] + right * side * -BESIDE)
		beside.append(to)
		return {"mine": mine, "theirs": beside}
	return {}

func _fire() -> void:
	var plan := _plan if not _plan.is_empty() else _find()
	_plan = {}
	if plan.is_empty() or get_tree().current_scene == null:
		return
	var p: Variant = PlayerManager.player
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var holder := Node3D.new()
	holder.name = "ExtraFootprints"
	get_tree().current_scene.add_child(holder)
	var mine: PackedVector3Array = plan.mine
	var theirs: PackedVector3Array = plan.theirs
	holder.global_position = mine[mine.size() - 1]
	var tex := EventDecals.shoe_print()
	# wetter nearer the player; theirs dry out as they walk off
	var mats := []
	for a: Variant in [0.45, 0.65, 0.82, 0.95]:
		var m := EventDecals.mark_material(tex, Color(WET, a), true)
		mats.append(m)
	var seen_points := []
	_lay(holder, space, mine, mats, 0.0, 1.0, 0.0, seen_points)
	_lay(holder, space, theirs, mats, 0.35, 0.95, 0.25, seen_points)
	var watch := VanishWhenUnseen.new()
	watch.points = seen_points
	watch.max_range = 40.0
	watch.give_up = 75.0
	watch.grace = 0.3
	watch.edge = 0.05
	holder.add_child(watch)
	var to: Vector3 = theirs[theirs.size() - 1]
	GameLog.event("EVENT", "footprints: %d along the trail, a second set walks off %.0f m away" % [holder.get_child_count() - 1, to.distance_to(p.global_position)])
	await get_tree().create_timer(randf_range(1.5, 3.0)).timeout
	EventSounds.play_at(get_tree(), SOFT_STEP, to + Vector3.UP * 0.3, -6.0, 30.0, 0.85)

## Prints down a path (left, right, left...), `wet_from`..`wet_to` (share of
## the wettest) from its start to its end, the feet's phase offset by
## `phase` steps. Adds the prints' spots (local) to `points` for the watcher.
func _lay(holder: Node3D, space: PhysicsDirectSpaceState3D, path: PackedVector3Array, mats: Array, wet_from: float, wet_to: float, phase: float, points: Array) -> void:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	if total < STEP:
		return
	var walked := STEP * phase
	var foot := 0
	var ex: Array[RID] = [PlayerManager.player.get_rid()]
	while walked < total:
		# where along the path
		var left := walked
		var at := path[0]
		var dir := Vector3.FORWARD
		for i in range(1, path.size()):
			var seg := path[i].distance_to(path[i - 1])
			if left <= seg or i == path.size() - 1:
				dir = (path[i] - path[i - 1])
				at = path[i - 1] + dir.normalized() * minf(left, seg)
				break
			left -= seg
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
		var right := dir.cross(Vector3.UP)
		at += right * (FEET if foot % 2 == 0 else -FEET)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.5, 0xFFFFFFFF, ex)
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.8:
			var wet := lerpf(wet_from, wet_to, walked / total)
			var mat: Material = mats[clampi(int(wet * mats.size()), 0, mats.size() - 1)]
			var mark := EventDecals.flat_mark(mat, Vector3.ZERO, Vector3.UP, dir.rotated(Vector3.UP, randf_range(-0.12, 0.12)), PRINT)
			holder.add_child(mark)
			mark.global_position = (hit.position as Vector3) + Vector3.UP * 0.012
			if foot % 2 == 1:
				mark.basis = mark.basis * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
			if foot % 3 == 0:
				points.append(holder.to_local(mark.global_position + Vector3.UP * 0.05))
		walked += STEP
		foot += 1
