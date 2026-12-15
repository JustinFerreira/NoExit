## No Exit
## Overtime Studios
## Opening Cutscene
## - The scene at the very start of the game: the view comes past the
##   player's car, turns round, and the killer walks up and kills them - then
##   Loop 0 starts in the office (Killer._on_animation_finished).
## - The scene inherits the story garage (Fitted/ParkingGarage_Fitted), so it
##   has the same lights and fog; only the player, killer, car and camera
##   stand somewhere else.

extends "res://Scripts/Levels/ParkingGarage.gd"

## Where the player's car is parked for the shot.
const CAR_SPOT := Vector3(33.57, 0.84, 44.06)

@onready var animation_player: AnimationPlayer = $AnimationPlayer

# (instead of the garage's own setup: no car swap, traps, bodies or music)
func _ready() -> void:
	UiManager.set_cursor_visible(false)
	PlayerManager.InAnimation = true

	# only the killer is about, and nothing else goes off near the player
	for other: String in ["WeepingAngel", "DisapearingEnemy"]:
		get_node(other).queue_free()

	# the car and everything attached to it
	var move := CAR_SPOT - player_car.global_position
	for n: Node3D in [player_car] + attached_objects:
		n.global_position += move

	# it walks straight up to them (no hanging back)
	$Killer.follow_distance_enabled = false

	AnimationManager.OpeningCutSceneAnimationPlayer = animation_player
	animation_player.play("OpeningCutscene")

	AudioManager.cancel_loop_sfx()

	_hide_far_objects()

	$CutSceneCamera.current = true
