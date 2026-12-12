## No Exit
## Overtime Studios
## Killer Teleport Area
## - When the player walks into the trigger area (not in Loop 0), the killer
##   (PlayerManager.Enemy) jumps, unseen, to the edge of the fog around the
##   player, off their screen (KillerBehindEvent.fog_edge_spot) - not right
##   next to them. If there's no such spot it uses one of the teleports
##   (picked at random). It won't fire again until COOLDOWN seconds after the
##   player has left the area, and not while the killer is on their screen.

extends Node3D

const KillerBehindEvent = preload("res://Scripts/Events/KillerBehindEvent.gd")

## Seconds after the player leaves before it can fire again.
const COOLDOWN := 240.0

## Places the killer can be sent to (it finds them by name, see
## Killer.find_teleport_target).
@export var teleports: Array[Node]
## True while it's used up (waiting for the cooldown).
@export var activated: bool = false

var cooldown_timer: Timer

func _ready() -> void:
	cooldown_timer = Timer.new()
	cooldown_timer.wait_time = COOLDOWN
	cooldown_timer.one_shot = true
	cooldown_timer.timeout.connect(_on_cooldown_timeout)
	add_child(cooldown_timer)

func _on_area_entered(area: Area3D) -> void:
	if PlayerManager.Loop0 or activated or teleports.is_empty():
		return
	if not HelperManager.is_player_area(area) or not PlayerManager.Enemy:
		return
	var k: Variant = PlayerManager.Enemy
	if k.has_method("on_player_screen") and k.on_player_screen(k.body_points()):
		return   # he'd vanish in plain view
	activated = true
	cooldown_timer.stop()
	_jump.call_deferred()   # (not inside the area signal)

func _jump() -> void:
	var k: Variant = PlayerManager.Enemy
	if not is_instance_valid(k) or not is_inside_tree():
		return
	var at := KillerBehindEvent.fog_edge_spot(get_tree())
	if at == Vector3.INF:
		k.find_teleport_target(teleports.pick_random().name)
		return
	if at.distance_to(PlayerManager.player.global_position) >= k.global_position.distance_to(PlayerManager.player.global_position):
		return   # he's already further out
	k.global_position = at
	if "velocity" in k:
		k.velocity = Vector3.ZERO
	if k.has_method("face_point"):
		k.face_point(PlayerManager.player.global_position)
	GameLog.event("EVENT", "killer teleport area: killer to the fog edge")

func _on_area_3d_area_exited(area: Area3D) -> void:
	if activated and HelperManager.is_player_area(area):
		cooldown_timer.start()

func _on_cooldown_timeout() -> void:
	activated = false
