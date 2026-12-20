## No Exit
## Overtime Studios
## Mirror Body
## - The player's body as mirrors show it (Mirror.gd, MirrorRunEvent's
##   double): the office NPC's skinned model - the player's own body with its
##   arms - in the player's material, the player's height, only on the
##   mirrors' layer.
## - Stands, and walks as fast as this node is moving (backwards when it
##   moves backwards). Under the player its head looks where they look
##   (HeadLookModifier.gd), the body turning after it, and it crouches with
##   them (CrouchModifier.gd).
## - Faces this node's +Z. Feet at this node's origin.

extends Node3D

const NPC_SCENE := preload("res://Assets/Characters/NPCS/NPC.tscn")
const PLAYER_MATERIAL := preload("res://Assets/Materials/Player.tres")
const CrouchModifier := preload("res://Scripts/Player/CrouchModifier.gd")
const HeadLookModifier := preload("res://Scripts/Player/HeadLookModifier.gd")
const Dance := preload("res://Scripts/NPCs/Dance.gd")
## Moving slower than this (units/s) is standing still.
const WALK_FROM := 0.5
## The walk animation looks right at about this speed (units/s)...
const WALK_PACE := 2.3
## ...and is never played slower or faster than this.
const PACE_RANGE := Vector2(0.7, 2.6)
## A jump this long (units) in one frame is a teleport, not a step.
const TELEPORT := 1.5
## Where in the walk (seconds) the arms hang at the sides.
const ARMS_DOWN := 0.1
## One breath (seconds), and how far the chest leans with it (radians).
const BREATH := 3.4
const BREATH_LEAN := 0.025
## How fast (radians/s) the body turns to face where the head looks while walking.
const BODY_CATCH_UP := 4.0

var material: StandardMaterial3D = PLAYER_MATERIAL

var _anim: AnimationPlayer
var _crouch: CrouchModifier
var _look: HeadLookModifier
var _body_yaw := NAN
var _last := Vector3.ZERO
var _velocity := Vector3.ZERO

## Builds the body for `player`, drawn on `layer_bits`. `shadow_only`: never
## seen, it only throws the player's shadow (Player.gd's ShadowBody).
func build(player: Node3D, layer_bits: int, shadow_only := false) -> void:
	var npc := NPC_SCENE.instantiate()
	var skeleton := npc.get_node("Skeleton3D") as Skeleton3D
	_anim = npc.get_node("AnimationPlayer") as AnimationPlayer
	for n: Node in [skeleton, _anim]:
		npc.remove_child(n)
		n.owner = null
		add_child(n)
	npc.free()
	for m in skeleton.find_children("*", "MeshInstance3D", true, false):
		m.material_override = material
		m.layers = layer_bits
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the player's standing height (the eyes, plus the top of the head)
	var eyes: float = player._stand_head_y * player.global_basis.get_scale().y
	var top := 0.0
	for i in skeleton.get_bone_count():
		top = maxf(top, skeleton.get_bone_global_rest(i).origin.y)
	skeleton.scale = Vector3.ONE * (eyes * 1.08 / top)
	_anim.root_node = NodePath("..")
	_anim.add_animation_library("walk", Dance._walk_lib())
	var stand := AnimationLibrary.new()
	stand.add_animation("idle", _stand_pose(skeleton))
	_anim.add_animation_library("stand", stand)
	_anim.play("stand/idle")
	_crouch = CrouchModifier.new()
	skeleton.add_child(_crouch)
	_look = HeadLookModifier.new()
	skeleton.add_child(_look)
	_last = global_position

func _process(delta: float) -> void:
	var player := get_parent()
	if player.has_method("get_look_yaw"):
		_face(player, delta)
		_crouch.amount = smoothstep(0.0, 1.0, player._crouch_amount)
	var moved := global_position - _last
	_last = global_position
	moved.y = 0.0
	if moved.length() > TELEPORT or delta <= 0.0:
		return
	_velocity = _velocity.lerp(moved / delta, minf(delta * 10.0, 1.0))
	var speed := _velocity.length()
	if speed < WALK_FROM:
		_anim.play("stand/idle", 0.25)
		_anim.speed_scale = 1.0
		return
	_anim.play("walk/mixamo_com", 0.2)
	var backwards := _velocity.dot(global_basis.z) < -0.3 * speed
	_anim.speed_scale = clampf(speed / WALK_PACE, PACE_RANGE.x, PACE_RANGE.y) * (-1.0 if backwards else 1.0)

## The body faces where the player looks, but the head turns first: the body
## only follows once the head is at its limit, or while walking.
func _face(player: Node3D, delta: float) -> void:
	var look: float = player.get_look_yaw()
	if is_nan(_body_yaw):
		_body_yaw = look
	var diff := wrapf(look - _body_yaw, -PI, PI)
	if _velocity.length() >= WALK_FROM:
		diff = move_toward(diff, 0.0, BODY_CATCH_UP * delta)
	diff = clampf(diff, -HeadLookModifier.YAW_LIMIT, HeadLookModifier.YAW_LIMIT)
	_body_yaw = look - diff
	global_rotation = Vector3(0.0, _body_yaw + PI, 0.0)
	_look.yaw = diff
	_look.pitch = player.camera.rotation.x

## Standing still, breathing: the walk's arms, with the hips and legs at rest.
## (The NPC's own idle sits at a desk, and "Old Man Idle" is hunched.)
func _stand_pose(skeleton: Skeleton3D) -> Animation:
	var walk := _anim.get_animation("walk/mixamo_com")
	var pose := Animation.new()
	pose.length = BREATH
	pose.loop_mode = Animation.LOOP_LINEAR
	for i in walk.get_track_count():
		var type := walk.track_get_type(i)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D:
			continue
		var path := walk.track_get_path(i)
		var bone := str(path.get_concatenated_subnames())
		var rest := skeleton.get_bone_rest(skeleton.find_bone(bone))
		var track := pose.add_track(type)
		pose.track_set_path(track, path)
		if type == Animation.TYPE_POSITION_3D:
			pose.position_track_insert_key(track, 0.0, rest.origin)
			continue
		var at_rest := bone.contains("Hips") or bone.contains("Leg") or bone.contains("Foot") or bone.contains("Toe")
		var turn := rest.basis.get_rotation_quaternion() if at_rest else walk.rotation_track_interpolate(i, ARMS_DOWN)
		pose.rotation_track_insert_key(track, 0.0, turn)
		if bone.ends_with("Spine1"):
			pose.rotation_track_insert_key(track, BREATH / 2.0, turn * Quaternion(Vector3.RIGHT, -BREATH_LEAN))
	return pose
