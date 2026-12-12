## No Exit
## Overtime Studios
## NPC Avoid
## - Keeps walking NPCs (the office workers, the janitor) out of each other
##   and out of the janitor's bucket. Static helpers - the walkers call
##   them every step:
##     dir = NpcAvoid.steer(me, pos, dir)  - bends the way they're heading
##         round anyone close ahead (everybody passes on their right, so
##         two coming face to face both step aside the same way)
##     pos = NpcAvoid.separate(me, pos)    - pushes them back out if they
##         still end up overlapping someone
## - Who counts: nodes in group "npc_body" (each NPC's root - RADIUS round
##   it) and "npc_obstacle" (things like the bucket - radius from their
##   "avoid_radius" meta, else 0.9). An obstacle with an "avoid_owner" meta
##   is left out for that owner (the janitor handles his own bucket).
## - Level units (the office is about 1.8x real size).
## - Someone at their spot is in the way of the next one: spot_taken().
## - on_floor(me, pos) keeps a position on the walkable navigation mesh
##   (so being pushed round people never shoves anyone into a wall).
## - Doorways (SwingDoors, group "npc_doorway") are narrower than two NPCs
##   side by side, so they're one way at a time: door_check(me, pos, goal).

## Within this of a doorway's middle, an NPC walking through it is using it.
const DOOR_NEAR := 4.6
## Their walk (pos -> goal) passes this close to its middle = going through.
const DOOR_LINE := 1.3
## This close to its middle = in the doorway itself.
const DOOR_INSIDE := 2.0
## Waiting at a doorway this long (seconds): go anyway.
const DOOR_GIVE_UP := 10.0
## Where to wait: this far back from the doorway and this far to the side.
const DOOR_WAIT_BACK := 2.9
const DOOR_WAIT_SIDE := 1.5
## Each pair of waiters after the first stands this much further back.
const DOOR_WAIT_ROW := 1.4
## A doorway: the wall is this far either side of its middle (with some to
## spare), and an NPC's middle keeps this far either side of the centre line
## (half the 2.1 doorway less half an NPC).
const DOOR_WALL := 0.8
const DOOR_ROOM := 0.45

static var _door_users := {}   # doorway -> {npc: [side it came from (+1/-1), last seen ms]}
static var _door_waits := {}   # npc -> [doorway, waiting since ms, side, last seen ms]

## Walking from `pos` toward `goal`: may `me` go on through a doorway?
## {wait, spot, inside}:
##   wait   - someone's coming through the other way: stand at `spot`
##            (beside the doorway, out of their way) until it's clear;
##   inside - in a doorway (`door`): walk straight (steering round people
##            there only shoves into the door frame; separate() still keeps
##            a gap behind whoever's in front), and keep to it with
##            in_doorway() instead of on_floor() - the navigation meshes
##            either side stop short of the wall (a link joins them), so
##            on_floor() would pull them back out of it every step.
## Call it every step of a walk: going quiet for half a second lets go of
## the doorway (someone who stopped to talk, or finished their walk).
static func door_check(me: Node3D, pos: Vector3, goal: Vector3) -> Dictionary:
	var out := {"wait": false, "spot": pos, "inside": false, "door": null}
	if not me.is_inside_tree():
		return out
	var now := Time.get_ticks_msec()
	for d in me.get_tree().get_nodes_in_group("npc_doorway"):
		if not is_instance_valid(d) or not d.is_inside_tree():
			continue
		var users: Dictionary = _door_users.get(d, {})
		for n: Variant in users.keys():
			if not is_instance_valid(n) or now - int(users[n][1]) > 500:
				users.erase(n)
		_door_users[d] = users
		var c: Vector3 = d.doorway()
		var off := _flat(pos - c)
		var dist := off.length()
		if dist > DOOR_NEAR:
			users.erase(me)
			continue
		var axis: Vector3 = d.through_axis()
		if axis == Vector3.ZERO:
			axis = off / dist if dist > 0.01 else Vector3.FORWARD
		var side := 1 if off.dot(axis) >= 0.0 else -1
		if users.has(me):
			users[me][1] = now
			if dist < DOOR_INSIDE:
				out.inside = true
				out.door = d
			continue
		# not going through this one (just walking past it)
		if dist > 1.0 and _segment_dist(c, pos, goal) > DOOR_LINE:
			continue
		var against := false
		for n: Variant in users:
			if int(users[n][0]) != side:
				against = true
		if against:
			var w: Array = _door_waits.get(me, [])
			var since: int = int(w[1]) if w.size() == 4 and w[0] == d else now
			_door_waits[me] = [d, since, side, now]
			if now - since < DOOR_GIVE_UP * 1000.0:
				# everyone waiting on this side gets a spot of their own (first
				# come: right of the doorway, then left, then a step further
				# back each), so nobody waits in the way of those coming out
				var turn := 0
				for n: Variant in _door_waits.keys():
					var o: Array = _door_waits[n]
					if not is_instance_valid(n) or now - int(o[3]) > 500:
						_door_waits.erase(n)
					elif n != me and o[0] == d and int(o[2]) == side and (int(o[1]) < since or (int(o[1]) == since and n.get_instance_id() < me.get_instance_id())):
						turn += 1
				out.wait = true
				out.spot = _wait_spot(me, c, axis, side, turn)
				return out
		users[me] = [side, now]
		_door_waits.erase(me)
		if dist < DOOR_INSIDE:
			out.inside = true
			out.door = d
	return out

## `pos` kept between the jambs of `door` (a doorway door_check() gave)
## while it's in the wall; off the floor either side of the wall it's left be.
static func in_doorway(door: Node3D, pos: Vector3) -> Vector3:
	if not is_instance_valid(door):
		return pos
	var c: Vector3 = door.doorway()
	var axis: Vector3 = door.through_axis()
	if axis == Vector3.ZERO:
		return pos
	var across := axis.cross(Vector3.UP).normalized()
	var off := _flat(pos - c)
	var along := off.dot(axis)
	if absf(along) > DOOR_WALL:
		return pos
	var lat := clampf(off.dot(across), -DOOR_ROOM, DOOR_ROOM)
	var p := Vector3(c.x, pos.y, c.z) + axis * along + across * lat
	return Vector3(p.x, pos.y, p.z)

## The `turn`-th place to wait on `side` of a doorway: right of it, then
## left, then a row further back each, skipping any the floor doesn't reach
## (furniture, a wall) - those would leave them standing in the way out.
static func _wait_spot(me: Node3D, c: Vector3, axis: Vector3, side: int, turn: int) -> Vector3:
	var right := (-axis * side).cross(Vector3.UP).normalized()
	var found := 0
	for k in 8:
		var want := c + axis * side * (DOOR_WAIT_BACK + float(k / 2) * DOOR_WAIT_ROW) + right * (1.0 if k % 2 == 0 else -1.0) * DOOR_WAIT_SIDE
		want.y = me.global_position.y
		var p := on_floor(me, want)
		if _flat(p - want).length() > 0.4:
			continue
		if found == turn:
			return p
		found += 1
	# nowhere beside it: well back from it, in line
	return on_floor(me, c + axis * side * (DOOR_WAIT_BACK + DOOR_WAIT_ROW * 3.0))

## Flat distance from `p` to the line from `a` to `b`.
static func _segment_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := _flat(b - a)
	var ap := _flat(p - a)
	var l := ab.length_squared()
	if l < 0.0001:
		return ap.length()
	var t := clampf(ap.dot(ab) / l, 0.0, 1.0)
	return (ap - ab * t).length()

## Is someone standing (or sitting) on `pos` (other than `me`)?
static func spot_taken(me: Node3D, pos: Vector3) -> bool:
	return not _around(me, pos, RADIUS * 1.6).is_empty()

## `pos` kept on the walkable navigation mesh (sideways only).
static func on_floor(me: Node3D, pos: Vector3) -> Vector3:
	if not me.is_inside_tree():
		return pos
	var p := NavigationServer3D.map_get_closest_point(me.get_world_3d().navigation_map, pos)
	if p == Vector3.ZERO and pos.length() > 1.0:
		return pos   # (no map yet)
	return Vector3(p.x, pos.y, p.z)

## Half an NPC's width.
const RADIUS := 0.6
## Start steering round someone this many radii (both added) away.
const LOOK := 2.2
## How hard to steer (relative to the walking direction).
const STEER := 1.6

## The obstacles near `pos`: [[position, radius], ...] (not `me`).
static func _around(me: Node3D, pos: Vector3, reach: float, standing_only := false) -> Array:
	var out: Array = []
	if not me.is_inside_tree():
		return out
	var tree := me.get_tree()
	for n in tree.get_nodes_in_group("npc_body"):
		if n == me or not (n is Node3D) or not n.is_inside_tree():
			continue
		if standing_only and n.get_meta("sitting", false):
			continue
		if _flat(n.global_position - pos).length() < reach:
			out.append([n.global_position, RADIUS])
	for n in tree.get_nodes_in_group("npc_obstacle"):
		if not (n is Node3D) or not n.is_inside_tree() or n.get_meta("avoid_owner", null) == me:
			continue
		if _flat(n.global_position - pos).length() < reach:
			out.append([n.global_position, float(n.get_meta("avoid_radius", 0.9))])
	return out

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

## The direction to walk instead of `dir` (flat, normalised) to get round
## whoever's close ahead.
static func steer(me: Node3D, pos: Vector3, dir: Vector3) -> Vector3:
	dir = _flat(dir)
	if dir.length() < 0.0001:
		return dir
	dir = dir.normalized()
	var push := Vector3.ZERO
	for o: Variant in _around(me, pos, (RADIUS + 1.0) * LOOK + 1.0):
		var away := _flat(pos - o[0])
		var d := away.length()
		var reach: float = (RADIUS + o[1]) * LOOK
		if d >= reach or d < 0.0001:
			continue
		var close := 1.0 - d / reach
		away /= d
		push += away * close
		# in the way ahead: go round it on the right
		if dir.dot(-away) > 0.2:
			push += dir.cross(Vector3.UP).normalized() * close * 1.2
	if push == Vector3.ZERO:
		return dir
	var out := dir + push * STEER
	# never turn right round (they'd walk back the way they came)
	if out.dot(dir) < -0.2:
		out = (out - dir * out.dot(dir)).normalized() * 0.9 + dir * -0.2
	return out.normalized() if out.length() > 0.0001 else dir

## `pos` pushed back out of anyone it overlaps (standing_only: not out of
## people sitting down - walking onto a seat between two of them).
static func separate(me: Node3D, pos: Vector3, standing_only := false) -> Vector3:
	for o: Variant in _around(me, pos, RADIUS * 2.0 + 2.0, standing_only):
		var away := _flat(pos - o[0])
		var d := away.length()
		var need: float = RADIUS + o[1]
		if d < need:
			if d < 0.0001:
				away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
				d = maxf(away.length(), 0.0001)
			pos += away / d * (need - d)
	return pos
