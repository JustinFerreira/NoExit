## No Exit
## Overtime Studios
## Vanish When Unseen
## - Put on something a garage event made (the distant killer, writing on a
##   wall, the rolling tire, the running stranger): once the player has SEEN
##   it and then looks away, it's gone - its parent is freed - like the
##   disappearing killer.
## - "Seen": one of `points` (local to the parent) on the player's screen
##   (the middle `1 - 2 * edge` of it), within `max_range`, nothing in the way.
## - Never seen within `give_up` seconds (or the player gets `forget_range`
##   away): it goes anyway, unseen.
## - `hold` = true keeps it (the runner while the killer is after it) - for
##   up to `hold_limit` seconds out of view in a row.
## - Static `can_see(tree, point, ...)` is the same test, for events
##   choosing a spot the player CAN'T see.

extends Node

signal gone

## Points to test, local to the parent (e.g. feet, chest, head).
var points: Array = [Vector3.ZERO]
var max_range := 60.0
## Fraction of the screen trimmed off each edge before it counts as seen
## (0 = anywhere on screen).
var edge := 0.08
## Seconds out of view (after being seen) before it goes.
var grace := 0.2
## Rays see everything but the click-only layer (invisible click volumes,
## like a runner's talk capsule, which would hide what they wrap).
const SIGHT_MASK := 0xFFFFFFFF & ~(1 << 6)

var give_up := 90.0
var forget_range := 70.0
var hold := false
var hold_limit := INF
## true once the player has seen it
var was_seen := false

var _unseen := 0.0
var _age := 0.0
var _held_unseen := 0.0

func _process(delta: float) -> void:
	var host := get_parent() as Node3D
	if host == null or not host.is_inside_tree():
		return
	_age += delta
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p):
		return
	var now_seen := false
	for local: Variant in points:
		if can_see(get_tree(), host.global_transform * (local as Vector3), max_range, edge):
			now_seen = true
			break
	if now_seen:
		was_seen = true
		_unseen = 0.0
		_held_unseen = 0.0
		return
	if hold:
		_held_unseen += delta
		if _held_unseen >= hold_limit:
			_vanish()
		return
	else:
		_held_unseen = 0.0
	if was_seen:
		_unseen += delta
		if _unseen >= grace:
			_vanish()
	elif _age > give_up or host.global_position.distance_to(p.global_position) > forget_range:
		_vanish()

func _vanish() -> void:
	set_process(false)
	gone.emit()
	get_parent().queue_free()

## The camera on screen right now (a minigame's too).
static func view_camera(tree: SceneTree) -> Camera3D:
	if tree == null or tree.root == null:
		return null
	return tree.root.get_viewport().get_camera_3d()

## Is this world point on the player's screen (less `edge` of it each side),
## within max_range, with nothing solid in between?
static func can_see(tree: SceneTree, point: Vector3, max_range: float = 80.0, edge: float = 0.0) -> bool:
	var cam := view_camera(tree)
	if cam == null or cam.is_position_behind(point):
		return false
	var from := cam.global_position
	if from.distance_to(point) > max_range:
		return false
	var rect := cam.get_viewport().get_visible_rect()
	rect = rect.grow_individual(-rect.size.x * edge, -rect.size.y * edge, -rect.size.x * edge, -rect.size.y * edge)
	if not rect.has_point(cam.unproject_position(point)):
		return false
	var exclude: Array[RID] = []
	if is_instance_valid(PlayerManager.player) and PlayerManager.player is CollisionObject3D:
		exclude.append(PlayerManager.player.get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, point, SIGHT_MASK, exclude)
	q.collide_with_areas = false
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit.position as Vector3).distance_to(point) < 0.3

## Is there a clear line from the player's eyes to the point (seen or not -
## turning round they would see it)?
static func in_line_of_sight(tree: SceneTree, point: Vector3) -> bool:
	var cam := view_camera(tree)
	if cam == null:
		return false
	var exclude: Array[RID] = []
	if is_instance_valid(PlayerManager.player) and PlayerManager.player is CollisionObject3D:
		exclude.append(PlayerManager.player.get_rid())
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, point, SIGHT_MASK, exclude)
	q.collide_with_areas = false
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit.position as Vector3).distance_to(point) < 0.3

## A spot on the navigation mesh `dist` (x..y) from the player, on their
## floor, that they can't see right now but could by turning (clear line from
## their eyes). min_off_view: degrees off the camera's facing it must be at
## least (0 = anywhere off screen). Vector3.INF = none found.
static func spot_out_of_view(tree: SceneTree, dist: Vector2, min_off_view: float = 0.0, tries: int = 24, need_line_of_sight: bool = true) -> Vector3:
	var p: Variant = PlayerManager.player
	var cam := view_camera(tree)
	if not is_instance_valid(p) or cam == null:
		return Vector3.INF
	var fwd: Vector3 = -cam.global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return Vector3.INF
	fwd = fwd.normalized()
	var map_rid: RID = p.get_world_3d().navigation_map
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for i in tries:
		var off := randf_range(deg_to_rad(min_off_view), PI) * (1.0 if randf() < 0.5 else -1.0)
		var dir := fwd.rotated(Vector3.UP, off)
		var want: Vector3 = p.global_position + dir * randf_range(dist.x, dist.y)
		var at: Vector3 = NavigationServer3D.map_get_closest_point(map_rid, want)
		if at.distance_to(want) > 3.0 or absf(at.y - p.global_position.y) > 1.5:
			continue   # off the deck / through a wall
		var d := Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length()
		if d < dist.x - 1.0:
			continue
		var head := at + Vector3.UP * 2.6
		var chest := at + Vector3.UP * 1.6
		if can_see(tree, head) or can_see(tree, chest):
			continue   # they'd see it appear
		if need_line_of_sight and not (in_line_of_sight(tree, head) or in_line_of_sight(tree, chest)):
			continue
		var floor_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 2.0, 0xFFFFFFFF, [p.get_rid()]))
		return floor_hit.position + Vector3.UP * 0.02 if floor_hit else at
	return Vector3.INF
