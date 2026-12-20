## No Exit
## Overtime Studios
## Garage Creature (base for Breaker.gd and Thief.gd)
## - A figure built from the office NPC's model (like RunnerFigure), tinted
##   and sized against the player, that runs along the navigation mesh:
##   head_for(point) then step(delta, speed) every frame. Footsteps follow
##   it. No body to bump into and not in the "enemy" group (it can't grab
##   the player - the killers' code never sees it).

extends Node3D

const OfficeWorker = preload("res://Scripts/Office/OfficeWorker.gd")
const NPC_SCENE := preload("res://Assets/Characters/NPCS/NPC.tscn")
const STEPS := preload("res://Assets/Audio/SFX/StepsFull.wav")
## The walk animation covers this many units a second at normal speed.
const WALK_ANIM_SPEED := 2.4

## Its colour, and height as a share of the player's.
var tint := Color(0.2, 0.2, 0.2)
var height_of_player := 1.0
var steps_db := -10.0

var _anim: AnimationPlayer
var _skel: Skeleton3D
var _path: PackedVector3Array = []
var _next := 0
var _steps: AudioStreamPlayer3D
var _player_h := 3.0

func _ready() -> void:
	_configure()   # (tint, height, steps - set by the subclass)
	add_to_group("garage_creature")
	var npc := NPC_SCENE.instantiate()
	_skel = npc.get_node("Skeleton3D") as Skeleton3D
	npc.remove_child(_skel)
	npc.free()
	add_child(_skel)
	_skel.owner = null
	_anim = AnimationPlayer.new()
	add_child(_anim)
	_anim.root_node = NodePath("..")
	_anim.add_animation_library("walk", OfficeWorker._lib("walk"))
	for m in _skel.get_children():
		if m is MeshInstance3D:
			var mat := (m as MeshInstance3D).get_active_material(0)
			var mine: StandardMaterial3D = mat.duplicate() if mat is StandardMaterial3D else StandardMaterial3D.new()
			mine.albedo_color = tint
			(m as MeshInstance3D).material_override = mine
	var p: Variant = PlayerManager.player
	if is_instance_valid(p) and is_instance_valid(p.CAMERA):
		_player_h = (p.CAMERA.global_position.y - p.global_position.y) * 1.08
		var lo := INF
		var hi := -INF
		for i in _skel.get_bone_count():
			var y := _skel.get_bone_global_rest(i).origin.y
			lo = minf(lo, y)
			hi = maxf(hi, y)
		if hi > lo:
			scale = Vector3.ONE * (_player_h * height_of_player / ((hi - lo) * 1.1))
	_anim.play("walk/mixamo_com")
	_steps = AudioStreamPlayer3D.new()
	_steps.stream = STEPS
	_steps.bus = "SFX"
	_steps.volume_db = steps_db
	_steps.max_distance = 30.0
	add_child(_steps)
	_steps.finished.connect(func() -> void: if _moving and is_inside_tree(): _steps.play())
	_creature_ready()

func _configure() -> void:
	pass

func _creature_ready() -> void:
	pass

var _moving := false

## A path over the navigation mesh to `to`.
func head_for(to: Vector3) -> void:
	_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, to, true)
	_next = 1

func path_done() -> bool:
	return _next >= _path.size()

## Moves along the path at `speed`; false once there's nothing left to walk.
func step(delta: float, speed: float) -> bool:
	if path_done():
		stand()
		return false
	var target: Vector3 = _path[_next]
	var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	# (a wider radius cuts the corners round parked cars; points already reached are
	# skipped in the same step, or a creature that repaths every frame never moves)
	while flat.length() < 0.15:
		_next += 1
		if path_done():
			return false
		target = _path[_next]
		flat = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var dir := flat.normalized()
	var pos := global_position + dir * minf(speed * delta, flat.length())
	pos.y = floor_on_path(get_world_3d(), pos, _path[_next - 1], target)
	global_position = pos
	face(dir, delta)
	_anim.speed_scale = speed / WALK_ANIM_SPEED * 0.75
	if not _moving:
		_moving = true
		_steps.play()
	_steps.pitch_scale = clampf(speed / 5.0, 0.8, 1.7)
	return true

## Feet on the floor at `pos`, between path points `from` and `to` (the nav mesh
## floats above the floor). Looked for only just round the path's own height
## there, so a car beside the path or the deck above a ramp isn't taken for it
## (once up there, a figure stayed on top, walking through the cars).
static func floor_on_path(world: World3D, pos: Vector3, from: Vector3, to: Vector3) -> float:
	var seg := Vector2(to.x - from.x, to.z - from.z).length()
	var left := Vector2(to.x - pos.x, to.z - pos.z).length()
	var y := lerpf(from.y, to.y, clampf(1.0 - left / seg, 0.0, 1.0)) if seg > 0.01 else to.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, y + 0.4, pos.z), Vector3(pos.x, y - 2.0, pos.z))
	q.collide_with_areas = false
	if is_instance_valid(PlayerManager.player):
		q.exclude = [PlayerManager.player.get_rid()]
	var hit := world.direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if hit else y

## Stops where it is (the walk held still).
func stand() -> void:
	_anim.speed_scale = 0.0
	_moving = false
	_steps.stop()

## Turns to face `dir` (the model faces +Z).
func face(dir: Vector3, delta: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	var want := Basis.looking_at(-dir.normalized())
	global_basis = global_basis.orthonormalized().slerp(want, minf(delta * 10.0, 1.0)).scaled(scale)

## A random nav-mesh point within `radius` of `around` (or anywhere).
func random_point_near(around: Vector3, radius: float) -> Vector3:
	var map := get_world_3d().navigation_map
	for i in 20:
		var q := NavigationServer3D.map_get_random_point(map, 1, true)
		if q != Vector3.ZERO and q.distance_to(around) < radius:
			return q
	var guess := around + Vector3(randf_range(0.0, radius), 0.0, 0.0).rotated(Vector3.UP, randf() * TAU)
	return NavigationServer3D.map_get_closest_point(map, guess)

func player_pos() -> Vector3:
	var p: Variant = PlayerManager.player
	return p.global_position if is_instance_valid(p) else Vector3.INF
