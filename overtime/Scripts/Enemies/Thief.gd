## No Exit
## Overtime Studios
## Thief (rogue, after the flashlight's unlocked - RogueRun "thief")
## - Faster than the player (SPEED vs their 7.5 sprint). It lurks around
##   them out of reach, and when they head for a car part it can beat them
##   to (they're within SNATCH_TRIGGER of it), it dashes in and takes it
##   from right in front of them.
## - With a part it runs to the nearest other enemy and stays by it,
##   holding the part up. Get within GRAB_BACK of it and it drops the part
##   and runs off (FLEE_TIME) - it won't snatch again for SNATCH_COOLDOWN.
## - The part is hidden while it's carried (a copy of its meshes is held)
##   and put back down, clickable again, where it's dropped.
## - Can't hurt the player (GarageCreature).

extends "res://Scripts/Enemies/GarageCreature.gd"

const SPEED := 9.0
const LURK_SPEED := 5.0
## Keeps about this far from the player while lurking (units).
const LURK_DIST := 16.0
const SNATCH_TRIGGER := 12.0
## The player's sprint speed (for "can it beat them there").
const PLAYER_SPEED := 7.5
const GRAB_BACK := 2.6
## Stays this close to the enemy it runs to.
const BY_ENEMY := 3.0
const FLEE_TIME := 5.0
const SNATCH_COOLDOWN := 15.0
## The car parts' nodes in the garage (see RogueRun._part_node).
const PART_NODES := ["GasCanisterPickUp", "BatteryPickup", "SpareTire"]

enum State { LURK, DASH, CARRY, FLEE }
var state := State.LURK
var _part: Node3D
var _carry: Node3D
var _t := 0.0
var _cooldown := 0.0
var _think := 0.0

func _configure() -> void:
	tint = Color(0.35, 0.3, 0.12)
	height_of_player = 0.85
	steps_db = -8.0

func _creature_ready() -> void:
	_lurk_spot()

func _physics_process(delta: float) -> void:
	_cooldown -= delta
	_think -= delta
	var me := global_position
	var pp := player_pos()
	match state:
		State.LURK:
			if _think <= 0.0:
				_think = 0.2
				var part := _part_to_snatch(pp)
				if part:
					_part = part
					state = State.DASH
					head_for(part.global_position)
					GameLog.event("EVENT", "thief dashes for %s" % part.name)
					return
			if not step(delta, LURK_SPEED) or (pp != Vector3.INF and me.distance_to(pp) < LURK_DIST * 0.5):
				_lurk_spot()
		State.DASH:
			if not _available(_part):
				state = State.LURK
				_lurk_spot()
				return
			var flat := Vector3(_part.global_position.x - me.x, 0.0, _part.global_position.z - me.z)
			if flat.length() < 1.4 or not step(delta, SPEED):
				if flat.length() < 2.5:
					_take(_part)
				else:
					state = State.LURK
					_lurk_spot()
		State.CARRY:
			_hold_part()
			if pp != Vector3.INF and me.distance_to(pp) < GRAB_BACK * (_player_h / 3.0):
				_drop()
				return
			var e := _nearest_enemy()
			if e and _think <= 0.0:
				_think = 0.5
				if me.distance_to(e.global_position) > BY_ENEMY:
					head_for(e.global_position)
				else:
					_path = []
			if path_done():
				stand()
				if pp != Vector3.INF:
					face(pp - me, delta)
			else:
				step(delta, SPEED)
		State.FLEE:
			_t -= delta
			if _t <= 0.0:
				state = State.LURK
				_lurk_spot()
			elif not step(delta, SPEED):
				_run_from(pp)

## A part the player is heading for that it can get to first (null if none).
func _part_to_snatch(pp: Vector3) -> Node3D:
	if _cooldown > 0.0 or pp == Vector3.INF or PlayerManager.hiding:
		return null
	for n: Variant in PART_NODES:
		var part := get_tree().current_scene.find_child(n, true, false) as Node3D
		if not _available(part):
			continue
		var dp := pp.distance_to(part.global_position)
		var dt := global_position.distance_to(part.global_position)
		if dp < SNATCH_TRIGGER and dt / SPEED < dp / PLAYER_SPEED + 1.0:
			return part
	return null

func _available(part: Node3D) -> bool:
	if not is_instance_valid(part) or not part.is_inside_tree() or not part.is_visible_in_tree() or part.has_meta("stolen"):
		return false
	for c in part.find_children("*", "Interactable", true, false):
		if c.is_interactable:
			return true
	return false

func _take(part: Node3D) -> void:
	state = State.CARRY
	_think = 0.0
	part.set_meta("stolen", true)
	part.visible = false
	_set_part_live(part, false)
	# a copy of its meshes in its hands
	_carry = Node3D.new()
	_carry.name = "ThiefCarry"
	get_tree().current_scene.add_child(_carry)
	var centre := part.global_position
	var box := AABB()
	var first := true
	for m in part.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		box = a if first else box.merge(a)
		first = false
	if not first:
		centre = box.get_center()
	_carry.global_position = centre
	for m in part.find_children("*", "MeshInstance3D", true, false):
		if m.name == "OutlineMask":
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = (m as MeshInstance3D).mesh
		copy.material_override = (m as MeshInstance3D).material_override
		for s in (m as MeshInstance3D).get_surface_override_material_count():
			copy.set_surface_override_material(s, (m as MeshInstance3D).get_surface_override_material(s))
		_carry.add_child(copy)
		copy.global_transform = (m as MeshInstance3D).global_transform
	AudioManager.play_sound(AudioManager.ItemPickup)
	PlayerManager.Hint("Something snatched the %s - get it back!" % part.name.trim_suffix("PickUp").trim_suffix("Pickup").capitalize().to_lower(), 4.0)
	GameLog.event("EVENT", "thief took %s" % part.name)

func _hold_part() -> void:
	if is_instance_valid(_carry):
		_carry.global_position = global_position + Vector3.UP * _player_h * 0.55 + global_basis.z.normalized() * _player_h * 0.15

## Lets go of the part at its feet and runs.
func _drop() -> void:
	if is_instance_valid(_part):
		_part.remove_meta("stolen")
		var at := HelperManager.floor_at(get_world_3d(), global_position + Vector3.UP * 0.3)
		_part.global_position = at + Vector3.UP * 0.05
		_part.visible = true
		_set_part_live(_part, true)
		GameLog.event("EVENT", "thief dropped %s" % _part.name)
	if is_instance_valid(_carry):
		_carry.queue_free()
	_part = null
	_cooldown = SNATCH_COOLDOWN
	state = State.FLEE
	_t = FLEE_TIME
	_run_from(player_pos())

func _set_part_live(part: Node3D, on: bool) -> void:
	for c in part.find_children("*", "CollisionShape3D", true, false):
		c.set_deferred("disabled", not on)
	for c in part.find_children("*", "Interactable", true, false):
		c.is_interactable = on

func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and e.is_visible_in_tree() and (best == null or e.global_position.distance_to(global_position) < best.global_position.distance_to(global_position)):
			best = e
	return best

## Somewhere about LURK_DIST from the player (off to one side).
func _lurk_spot() -> void:
	var pp := player_pos()
	if pp == Vector3.INF:
		head_for(random_point_near(global_position, 25.0))
		return
	var dir := (global_position - pp)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD
	dir = dir.rotated(Vector3.UP, randf_range(-1.2, 1.2))
	head_for(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, pp + dir * LURK_DIST))

func _run_from(pp: Vector3) -> void:
	var away := global_position - pp if pp != Vector3.INF else Vector3.FORWARD
	away.y = 0.0
	away = away.normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6))
	head_for(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, global_position + away * 30.0))

func _exit_tree() -> void:
	if is_instance_valid(_carry):
		_carry.queue_free()
