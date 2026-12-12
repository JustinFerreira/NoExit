## No Exit
## Overtime Studios
## Runner Figure (the running stranger - RunnerEvent)
## - A person (the office NPC's model) running through the garage: follows a
##   path over the navigation mesh to `goal`, then on to somewhere else, and
##   keeps going. Gone the moment the player has seen them and looks away
##   (VanishWhenUnseen) - or never seen, after a while.
## - A killer that sees them (clear line, within KILLER_SIGHT) goes after
##   them (Killer.chase_prey) - they run on, and stay while chased. Caught
##   (caught_by): they fall dead ("Zombie Dying"), and the body goes once
##   the player has seen it and looks away.
## - Just a model (no body to bump into, not in the "enemy" group).

extends Node3D

const OfficeWorker = preload("res://Scripts/Office/OfficeWorker.gd")
const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const NPC_SCENE := preload("res://Assets/Characters/NPCS/NPC.tscn")
## A proper run, if one's ever added (a Mixamo "Running" fbx) - else the walk, sped up.
const RUN_ANIM := "res://Assets/Characters/Animations/Running.fbx"
const DIE_ANIM := "res://Assets/Characters/Animations/Zombie Dying.fbx"
const STEPS := preload("res://Assets/Audio/SFX/StepsFull.wav")
const SPLAT := preload("res://Assets/Audio/SFX/squoosh.mp3")
const THUD := preload("res://Assets/Audio/SFX/thud4.wav")

## Units a second (the player walks 5, sprints 7.5).
const SPEED := 6.2
const CHASED_SPEED := 7.2
## The walk animation covers this many units a second at normal speed.
const WALK_ANIM_SPEED := 2.4
## A killer this close with a clear line sees them.
const KILLER_SIGHT := 32.0
## Their height, as a share of the player's.
const HEIGHT_OF_PLAYER := 0.97

## Where they run first (set before adding to the tree).
var goal := Vector3.INF

var _anim: AnimationPlayer
var _skel: Skeleton3D
var _path: PackedVector3Array = []
var _next := 0
var _dead := false
var _chaser: Node = null
var _watch: Node
var _steps: AudioStreamPlayer3D
var _look_t := 0.0
var _run_name := "run/mixamo_com"

static var _libs := {}

func _ready() -> void:
	var npc := NPC_SCENE.instantiate()
	_skel = npc.get_node("Skeleton3D") as Skeleton3D
	npc.remove_child(_skel)
	npc.free()
	add_child(_skel)
	_skel.owner = null
	_anim = AnimationPlayer.new()
	add_child(_anim)
	_anim.root_node = NodePath("..")
	if ResourceLoader.exists(RUN_ANIM):
		_anim.add_animation_library("run", _lib(RUN_ANIM, true))
	else:
		_anim.add_animation_library("walk", OfficeWorker._lib("walk"))
		_run_name = "walk/mixamo_com"
	if ResourceLoader.exists(DIE_ANIM):
		_anim.add_animation_library("die", _lib(DIE_ANIM, false))
	# a shirt of their own
	var tint := Color.from_hsv(randf(), randf_range(0.1, 0.3), randf_range(0.6, 0.9))
	for m in _skel.get_children():
		if m is MeshInstance3D:
			var mat: Variant = m.get_active_material(0)
			if mat is StandardMaterial3D:
				var mine: StandardMaterial3D = mat.duplicate()
				mine.albedo_color = tint
				m.material_override = mine
	# sized against the player
	var p: Variant = PlayerManager.player
	if is_instance_valid(p) and is_instance_valid(p.CAMERA):
		var player_h: float = (p.CAMERA.global_position.y - p.global_position.y) * 1.08
		var lo := INF
		var hi := -INF
		for i in _skel.get_bone_count():
			var y := _skel.get_bone_global_rest(i).origin.y
			lo = minf(lo, y)
			hi = maxf(hi, y)
		if hi > lo:
			scale = Vector3.ONE * (player_h * HEIGHT_OF_PLAYER / ((hi - lo) * 1.1))
	_anim.play(_run_name)
	_anim.speed_scale = _anim_speed(SPEED)
	_steps = AudioStreamPlayer3D.new()
	_steps.stream = STEPS
	_steps.bus = "SFX"
	_steps.volume_db = -8.0
	_steps.max_distance = 35.0
	_steps.pitch_scale = 1.5
	add_child(_steps)
	_steps.play()
	_steps.finished.connect(_step_again)
	_watch = VanishWhenUnseen.new()
	_watch.points = [Vector3.UP * 0.5, Vector3.UP * 1.0, Vector3.UP * 1.6]   # (local - scaled with them)
	_watch.give_up = 25.0
	_watch.grace = 0.35
	add_child(_watch)
	if goal != Vector3.INF:
		_head_for(goal)

func _anim_speed(units: float) -> float:
	if _run_name.begins_with("run"):
		return 1.0 * units / SPEED
	return units / WALK_ANIM_SPEED * 0.75

static func _lib(path: String, loop: bool) -> AnimationLibrary:
	if _libs.has(path):
		return _libs[path]
	var sc: Node = load(path).instantiate()
	var src := sc.get_node("AnimationPlayer") as AnimationPlayer
	var a: Animation = src.get_animation(src.get_animation_list()[0]).duplicate()
	sc.free()
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var lib := AnimationLibrary.new()
	lib.add_animation("mixamo_com", a)
	_libs[path] = lib
	return lib

func _head_for(to: Vector3) -> void:
	var map_rid := get_world_3d().navigation_map
	_path = NavigationServer3D.map_get_path(map_rid, global_position, to, true)
	_next = 1

## Somewhere else to run to, away from where they are (and from any chaser).
func _new_goal() -> void:
	var map_rid := get_world_3d().navigation_map
	var away := -global_basis.z
	if is_instance_valid(_chaser):
		away = global_position - (_chaser as Node3D).global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	for i in 10:
		var want := global_position + away.rotated(Vector3.UP, randf_range(-1.0, 1.0)) * randf_range(18.0, 35.0)
		var at := NavigationServer3D.map_get_closest_point(map_rid, want)
		if absf(at.y - global_position.y) < 1.5 and at.distance_to(global_position) > 8.0:
			_head_for(at)
			return
	_head_for(NavigationServer3D.map_get_random_point(map_rid, 1, true))

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_chaser_check(delta)
	_watch.hold = is_instance_valid(_chaser) and "prey" in _chaser and _chaser.prey == self
	var speed := CHASED_SPEED if _watch.hold else SPEED
	_anim.speed_scale = _anim_speed(speed)
	if _next >= _path.size():
		_new_goal()
		if _path.size() < 2:
			return
	var target: Vector3 = _path[_next]
	var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if flat.length() < 0.6:
		_next += 1
		return
	var dir := flat.normalized()
	var step := minf(speed * delta, flat.length())
	var pos := global_position + dir * step
	# feet on the floor (the nav mesh floats above it)
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.5, pos + Vector3.DOWN * 2.5)
	q.collide_with_areas = false
	if is_instance_valid(PlayerManager.player):
		q.exclude = [PlayerManager.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	pos.y = hit.position.y if hit else target.y
	global_position = pos
	# face where they're running (the model faces +Z)
	var want := Basis.looking_at(-dir)
	global_basis = global_basis.orthonormalized().slerp(want, minf(delta * 10.0, 1.0)).scaled(scale)

## A killer that can see them goes after them.
func _chaser_check(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0 or (is_instance_valid(_chaser) and _chaser.prey == self):
		return
	_look_t = 0.25
	var space := get_world_3d().direct_space_state
	for k in get_tree().get_nodes_in_group("enemy"):
		if not k.has_method("chase_prey") or not (k is Node3D) or not k.is_visible_in_tree():
			continue
		var eye: Vector3 = k.global_position + Vector3.UP * 2.5
		var me := global_position + Vector3.UP * 1.6
		if eye.distance_to(me) > KILLER_SIGHT:
			continue
		var ex: Array[RID] = [k.get_rid()]
		var q := PhysicsRayQueryParameters3D.create(eye, me, 0xFFFFFFFF, ex)
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.collider == PlayerManager.player or (hit.position as Vector3).distance_to(me) > 0.5):
			continue
		if k.chase_prey(self):
			_chaser = k
			_new_goal()   # away from it
			return

## The killer got them: they drop dead where they are.
func caught_by(_k: Node) -> void:
	if _dead:
		return
	_dead = true
	_steps.stop()
	GameLog.event("EVENT", "runner caught by the killer")
	EventSounds.play_at(get_tree(), SPLAT, global_position + Vector3.UP * 1.5, -2.0, 40.0)
	if _anim.has_animation("die/mixamo_com"):
		_anim.speed_scale = 1.0
		_anim.play("die/mixamo_com", 0.15)
		get_tree().create_timer(1.2).timeout.connect(_thud)
	else:
		_anim.stop()
		rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	# the body stays until the player has seen it and looked away
	_watch.hold = false
	_watch.was_seen = false
	_watch.give_up = 60.0
	_watch._age = 0.0
	_watch.points = [Vector3.UP * 0.2, Vector3.UP * 0.5]

func _thud() -> void:
	if is_inside_tree():
		EventSounds.play_at(get_tree(), THUD, global_position, -4.0, 30.0)

func _step_again() -> void:
	if not _dead and is_inside_tree():
		_steps.play()
