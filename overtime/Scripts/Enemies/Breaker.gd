## No Exit
## Overtime Studios
## Breaker (rogue blackout rounds - RogueRun "breaker")
## - A dark figure that wants the garage dark, for the shade: it wanders,
##   and whenever a power box is on (PowerBox.is_on) it walks to it and
##   pulls it (PULL_TIME) - that deck goes dark again (PowerBox.cut) and the
##   box can be thrown again.
## - The player's flashlight on it while it's at a box scares it off for
##   SCARED_TIME (it runs away and comes back later) - that's how to stop it.
## - Can't hurt the player (GarageCreature).

extends "res://Scripts/Enemies/GarageCreature.gd"

const GarageBlackout = preload("res://Scripts/Environment/GarageBlackout.gd")
const WALK := 4.0
const RUN := 7.0
## Seconds at a box before it's cut.
const PULL_TIME := 2.0
## Run off this long when the flashlight catches it at a box.
const SCARED_TIME := 6.0
## Stands this far out in front of a box to pull it (units).
const AT_BOX := 1.3

enum State { WANDER, GO, PULL, SCARED }
var state := State.WANDER
var _box: Node3D
var _t := 0.0
var _check := 0.0

func _configure() -> void:
	tint = Color(0.09, 0.08, 0.07)
	height_of_player = 1.08
	steps_db = -14.0

func _creature_ready() -> void:
	_wander()

func _wander() -> void:
	state = State.WANDER
	head_for(random_point_near(global_position, 30.0))

func _physics_process(delta: float) -> void:
	match state:
		State.WANDER:
			_check -= delta
			if _check <= 0.0:
				_check = 1.0
				_box = _lit_box()
				if _box:
					state = State.GO
					head_for(_box_front())
					return
			if not step(delta, WALK):
				_wander()
		State.GO:
			if not is_instance_valid(_box) or not _box.is_on():
				_wander()
				return
			if not step(delta, WALK * 1.2):
				state = State.PULL
				_t = PULL_TIME
				GameLog.event("EVENT", "breaker at %s" % _box.name)
		State.PULL:
			if not is_instance_valid(_box) or not _box.is_on():
				_wander()
				return
			face(_box.global_position - global_position, delta)
			if _flashlight_on_me():
				_scared()
				return
			_t -= delta
			if _t <= 0.0:
				_box.cut()
				_wander()
		State.SCARED:
			_t -= delta
			if not step(delta, RUN) or _t <= 0.0:
				if _t <= 0.0:
					_wander()
				else:
					head_for(random_point_near(global_position, 30.0))

## The nearest power box that's on (null if none).
func _lit_box() -> Node3D:
	var b := GarageBlackout.of(get_tree())
	if b == null:
		return null
	var best: Node3D = null
	for box: Variant in b.boxes:
		if is_instance_valid(box) and box.is_on() and (best == null or box.global_position.distance_to(global_position) < best.global_position.distance_to(global_position)):
			best = box
	return best

func _box_front() -> Vector3:
	var out := _box.global_basis.z.normalized() * AT_BOX
	return NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, _box.global_position + out)

func _flashlight_on_me() -> bool:
	var me: Array[RID] = []
	for f: Variant in [0.5, 0.85]:
		if GarageBlackout.is_lit(get_world_3d(), global_position + Vector3.UP * _player_h * f, me, false):
			return true
	return false

func _scared() -> void:
	GameLog.event("EVENT", "breaker scared off by the flashlight")
	state = State.SCARED
	_t = SCARED_TIME
	var away := global_position - player_pos()
	away.y = 0.0
	head_for(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, global_position + away.normalized() * 25.0))
