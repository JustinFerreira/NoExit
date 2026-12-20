## No Exit
## Overtime Studios
## Elevator Music
## - The muzak inside an elevator. Only heard close up (max_hearing_distance).
## - Keeps playing across levels: when the level changes (GameState's
##   leaving_level) the song's position is remembered, and the elevator music
##   in the next level picks up from exactly that spot - so riding the
##   elevator between floors the song carries straight on.
## - Riding it (the player inside, in earshot): the song is handed to
##   AudioManager to keep playing while the next level loads (GameState
##   changes level in stages), and taken back from there on arrival.

extends AudioStreamPlayer3D

## Volume of the hand-over copy (it isn't 3D - measured to match what it sounds like
## from inside the elevator).
const CARRY_VOLUME_DB := -19.0

@export var max_hearing_distance: float = 4.0

## Song position handed from the level being left to the next one (-1 = none).
static var _carried_position := -1.0

func _ready() -> void:
	max_distance = max_hearing_distance
	GameState.leaving_level.connect(_on_leaving_level)
	# carried through the loading by AudioManager: take it back from there
	var held := AudioManager.take_carried_elevator_music()
	if held >= 0.0:
		_carried_position = held
	if _carried_position >= 0.0 and stream and _carried_position < stream.get_length():
		play(_carried_position)
		# every elevator in this level starts from it, then it's used up
		_clear_carry.call_deferred()
	else:
		play()

func _on_leaving_level() -> void:
	if playing:
		_carried_position = get_playback_position()
		# the player's in here riding it: keep it playing through the loading
		var p: Variant = PlayerManager.player
		if is_instance_valid(p) and p.global_position.distance_to(global_position) <= max_hearing_distance:
			AudioManager.carry_elevator_music(stream, _carried_position, CARRY_VOLUME_DB, bus)

static func _clear_carry() -> void:
	_carried_position = -1.0
