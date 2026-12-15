## No Exit
## Overtime Studios
## Time Clock
## - The punch clock on the office wall by the elevator. Clicking it brings up
##   the time card being played (TimeCards.gd): clocking out saves the game
##   right here (SaveManager), and loading it puts the player back in front of
##   the clock (stand_here).

extends Interactable

const TimeCards := preload("res://Scripts/UI/TimeCards.gd")
const SCREEN := "time_clock"

var _layer: CanvasLayer

func _on_interacted(_body: Variant) -> void:
	if UiManager.any_screen_open():
		return
	mark_used()
	UiManager.open_screen(SCREEN)
	_layer = CanvasLayer.new()
	_layer.layer = UiManager.LAYER_MENU
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS   # the game is paused behind it
	add_child(_layer)
	var cards: Control = TimeCards.clock()
	_layer.add_child(cards)
	cards.closed.connect(_close)
	cards.clocked_out.connect(func() -> void:
		var saved := SaveManager.clock_out()
		if saved:
			AudioManager.play_sound(AudioManager.ElevatorDing)
		cards.stamp("CLOCKED OUT" if saved else "Jammed. Not saved."))
	cards.left_to_menu.connect(func() -> void:
		_close()
		GameState.change_level("res://Menus/MainMenu.tscn"))

func _close() -> void:
	UiManager.close_screen(SCREEN)
	_layer.queue_free()

## Puts the player in front of the clock, facing it.
func stand_here(player: Node3D) -> void:
	var spot: Marker3D = $Stand
	player.global_position = Vector3(spot.global_position.x, player.global_position.y, spot.global_position.z)
	player.global_rotation.y = spot.global_rotation.y
