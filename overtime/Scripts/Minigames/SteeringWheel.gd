## No Exit
## Overtime Studios
## Last updated 2/14/26 by Justin Ferreira
## Steering Wheel Script
## - starts hot wire minigame, lets player know what theyre missing
## allows player to beat game

extends Interactable

func _ready() -> void:
	super._ready()
	AnimationManager.SteeringWheelFlash = self
	UiManager.register_panel("hotwire", $"../../Head/Car_Cam/Minigame")
func _process(_delta: float) -> void:
	#Event Manager fix when finished minigame one it does this, unsure if the is_interactable even applies here.
	if PlayerManager.minigameOnePassed:
		is_interactable = true


func _on_interacted(_body: Variant) -> void:
	if RogueRun.active:
		_rogue_start_car()
		return
	if PlayerManager.Loop0:
		EventManager.Loop0SteeringClicked = true
		AnimationManager.HoodFlash.is_interactable = true
		PlayerManager.CharacterDialog(EventManager.loop0_no_battery)
		AudioManager.play_sound(AudioManager.Thud4)
	if PlayerManager.minigameOnePassed && PlayerManager.minigameTwoPassed && PlayerManager.minigameThreePassed:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		AudioManager.play_sound(AudioManager.CarStart)
		SaveManager.finish_story()
		GameState.change_level("res://Menus/MainMenu.tscn")
	elif PlayerManager.minigameOnePassed and not PlayerManager.minigameTwoPassed and not PlayerManager.minigameThreePassed:
		PlayerManager.CharacterDialog(EventManager.need_battery_and_gas)
		AudioManager.play_sound(AudioManager.Thud4)
	elif PlayerManager.minigameOnePassed and PlayerManager.minigameTwoPassed and not PlayerManager.minigameThreePassed:
		PlayerManager.CharacterDialog(EventManager.need_battery)
		AudioManager.play_sound(AudioManager.Thud4)
	elif PlayerManager.minigameOnePassed and not PlayerManager.minigameTwoPassed and PlayerManager.minigameThreePassed:
		PlayerManager.CharacterDialog(EventManager.need_gas)
		AudioManager.play_sound(AudioManager.CarStartNoGas)
	elif not PlayerManager.Loop0:
		PlayerManager.minigameOne = true
		PlayerManager.MiniGameModeOn()



## Rogue mode: the car starts once this round's problems are all fixed
## (round won); otherwise it says what's still wrong.
func _rogue_start_car() -> void:
	if RogueRun.problems.has(RogueRun.HOTWIRE) and not PlayerManager.minigameOnePassed:
		PlayerManager.minigameOne = true
		PlayerManager.MiniGameModeOn()
		return
	var missing := RogueRun.unfixed_problems()
	if missing.is_empty():
		AudioManager.play_sound(AudioManager.CarStart)
		RogueRun.complete_round()
		return
	AudioManager.play_sound(AudioManager.CarStartNoGas if missing.has(RogueRun.GAS) else AudioManager.Thud4)
	PlayerManager.CharacterDialog("It won't start. It still has %s." % RogueRun.describe(missing))
