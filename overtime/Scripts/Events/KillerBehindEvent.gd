## No Exit
## Overtime Studios
## Killer Teleport Event (COMMON but uncommon - low weight, long cooldown;
## can still happen a few times a run - see GarageEvent)
## - One of the enemies in the level (picked at random - the killer, or any
##   other) is moved, unseen, to the edge of the fog around the player
##   (FOG_EDGE - where he's only a shape) somewhere off their screen, with a
##   clear line to them: turn round and he's out there, closer than he was.
##   One soft footstep where he now stands is the only clue.
## - Only when it can happen unseen: the enemy must be off the player's screen
##   where it is now, further than FOG_EDGE, and the new spot out of view too.
## - Put on some of the ceiling lights at load (EventDirector). The garage's
##   placed killer teleport area uses the same spot (fog_edge_spot).

extends "res://Scripts/Events/GarageEvent.gd"

const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const STEP := preload("res://Assets/Audio/SFX/Footsteps/LeftStep2.wav")

## How far from the player it turns up (garage units, random in this range):
## the edge of the fog (GarageEvent.FOG_HIDE_DISTANCE is where shapes fade).
const FOG_EDGE := Vector2(22.0, 30.0)

func _init() -> void:
	tier = Tier.COMMON
	kind = "killer_behind"
	kind_cooldown = 300.0
	weight = 0.3

## Enemies that could do it: switched on, further off than they'd end up,
## and not on the player's screen.
func _candidates() -> Array:
	var out := []
	var p: Variant = PlayerManager.player
	if PlayerManager.no_enemy or PlayerManager.dying or PlayerManager.hiding or not is_instance_valid(p):
		return out
	for k in get_tree().get_nodes_in_group("enemy"):
		if not (k is Node3D) or not k.is_inside_tree() or not k.is_visible_in_tree():
			continue
		if k.global_position.distance_to(p.global_position) <= FOG_EDGE.y:
			continue
		if k.has_method("on_player_screen") and k.on_player_screen(k.body_points()):
			continue
		out.append(k)
	return out

func can_fire() -> bool:
	return not _candidates().is_empty() and fog_edge_spot(get_tree()) != Vector3.INF

## A spot at the edge of the fog round the player, off their screen (one
## they could see by turning, if there is one).
static func fog_edge_spot(tree: SceneTree) -> Vector3:
	var at := VanishWhenUnseen.spot_out_of_view(tree, FOG_EDGE, 0.0, 16, true)
	if at == Vector3.INF:
		at = VanishWhenUnseen.spot_out_of_view(tree, FOG_EDGE, 0.0, 12, false)
	return at

func _fire() -> void:
	var list := _candidates()
	if list.is_empty():
		return
	var k: Node3D = list.pick_random()
	var at := fog_edge_spot(get_tree())
	if at == Vector3.INF:
		return
	k.global_position = at
	if "velocity" in k:
		k.velocity = Vector3.ZERO
	if k.has_method("face_point"):
		k.face_point(PlayerManager.player.global_position)
	# one soft step, right where it now stands
	await get_tree().create_timer(randf_range(0.4, 0.9)).timeout
	EventSounds.play_at(get_tree(), STEP, at + Vector3.UP * 0.2, -10.0, 25.0, 0.9)
