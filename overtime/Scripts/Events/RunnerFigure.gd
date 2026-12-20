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
##   the player has seen it and looks away. Any enemy that reaches them
##   (TOUCH_KILL) kills them too.
## - Clicked (a body on the click layer only, so nothing bumps into it):
##   they stop, face the player and say one of LINES, then run on.
## - Out of view HOLD_LIMIT seconds, they're gone even while chased.
## - Just a model (no body to bump into, not in the "enemy" group).

extends Node3D

const OfficeWorker = preload("res://Scripts/Office/OfficeWorker.gd")
const GarageCreature = preload("res://Scripts/Enemies/GarageCreature.gd")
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
## Any enemy this close kills them.
const TOUCH_KILL := 1.3
## Their height, as a share of the player's (each one varies a little round it).
const HEIGHT_OF_PLAYER := 0.97
## Chased but out of view this long: gone anyway (else a chase that never
## ends keeps them about all round).
const HOLD_LIMIT := 8.0
## Stood still this long after being clicked (and a line said).
const TALK_TIME := 3.0
const CLICK_LAYER := 1 << 6
const LINES: Array[String] = [
	"Don't stop. Whatever you do, don't stop moving.",
	"You're still here too? I can't find the way out.",
	"It was right behind me. Right behind me!",
	"Have you seen my car? It was on this level. I swear it was.",
	"Don't let it see you. It can hear you breathing.",
	"I clocked out hours ago. Why is it still night?",
	"The exit signs lie. They all point back here.",
	"Get away from me! ...Sorry. I thought you were... it.",
	"Every level looks the same. Every single one.",
	"If you find a way out, don't come back for me.",
]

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
var _talk_t := 0.0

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
	# (it multiplies the one brown NPC texture, so it has to be strong to show)
	var tint := Color.from_hsv(randf(), randf_range(0.35, 0.75), randf_range(0.75, 1.0)).lightened(randf_range(0.0, 0.35))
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
			scale = Vector3.ONE * (player_h * HEIGHT_OF_PLAYER * randf_range(0.86, 1.08) / ((hi - lo) * 1.1))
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
	_watch.grace = 3.0   # (out of view this long after being seen: gone)
	_watch.hold_limit = HOLD_LIMIT
	add_child(_watch)
	_add_talk_body()
	if goal != Vector3.INF:
		_head_for(goal)

## Something the player can click to talk to them (the NPC base class: a
## random line, outlined like the office NPCs).
func _add_talk_body() -> void:
	var body: Variant = StaticBody3D.new()   # (Variant: NPC's fields only exist once its script is on)
	body.set_script(NPC)
	body.name = "Talk"
	body.collision_layer = CLICK_LAYER
	body.collision_mask = 0
	body.idle_on_ready = false
	body.random_lines = LINES
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35 / scale.x
	cap.height = 1.8 / scale.x
	shape.shape = cap
	shape.position = Vector3.UP * cap.height * 0.5
	body.add_child(shape)
	add_child(body)
	body.interacted.connect(_talked_to)

## Clicked: stop and face the player a moment (the line is said by NPC).
func _talked_to(_by: Variant) -> void:
	if _dead:
		return
	_talk_t = TALK_TIME
	_anim.pause()
	_steps.stop()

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
	if _talk_t > 0.0:
		_talk_t -= delta
		_watch.hold = true
		var p: Variant = PlayerManager.player
		if is_instance_valid(p):
			var to := Vector3((p as Node3D).global_position.x - global_position.x, 0.0, (p as Node3D).global_position.z - global_position.z)
			if to.length() > 0.01:
				global_basis = global_basis.orthonormalized().slerp(Basis.looking_at(-to.normalized()), minf(delta * 8.0, 1.0)).scaled(scale)
		if _talk_t <= 0.0 or (is_instance_valid(_chaser) and "prey" in _chaser and _chaser.prey == self):
			_talk_t = 0.0
			_anim.play(_run_name)
			_steps.play()
		return
	_watch.hold = is_instance_valid(_chaser) and "prey" in _chaser and _chaser.prey == self
	var speed := CHASED_SPEED if _watch.hold else SPEED
	_anim.speed_scale = _anim_speed(speed)
	if _next >= _path.size():
		_new_goal()
		if _path.size() < 2:
			return
	var target: Vector3 = _path[_next]
	var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if flat.length() < 0.15:   # (a wider radius cuts the corners round parked cars)
		_next += 1
		return
	var dir := flat.normalized()
	var step := minf(speed * delta, flat.length())
	var pos := global_position + dir * step
	pos.y = GarageCreature.floor_on_path(get_world_3d(), pos, _path[_next - 1], target)
	global_position = pos
	# face where they're running (the model faces +Z)
	var want := Basis.looking_at(-dir)
	global_basis = global_basis.orthonormalized().slerp(want, minf(delta * 10.0, 1.0)).scaled(scale)

## A killer that can see them goes after them.
func _chaser_check(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0:
		return
	_look_t = 0.25
	var chased: bool = is_instance_valid(_chaser) and _chaser.prey == self
	var space := get_world_3d().direct_space_state
	for k in get_tree().get_nodes_in_group("enemy") + get_tree().get_nodes_in_group("garage_creature"):
		if not (k is Node3D) or not k.is_visible_in_tree():
			continue
		# any enemy that reaches them kills them (not only the ones that hunt)
		if (k as Node3D).global_position.distance_to(global_position) < TOUCH_KILL:
			caught_by(k)
			return
		if not k.has_method("chase_prey"):
			continue
		var eye: Vector3 = k.global_position + Vector3.UP * 2.5
		var me := global_position + Vector3.UP * 1.6
		if chased or eye.distance_to(me) > KILLER_SIGHT:
			continue
		var ex: Array[RID] = [k.get_rid()]
		var q := PhysicsRayQueryParameters3D.create(eye, me, VanishWhenUnseen.SIGHT_MASK, ex)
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
	if has_node("Talk"):
		get_node("Talk").queue_free()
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
