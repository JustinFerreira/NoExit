## No Exit
## Overtime Studios
## Main Menu
## - The main menu: play (the save slots - TimeCards.gd), Loop Select (unlocked loops, all of
##   them in dev mode), the review levels, settings and quit.

extends CanvasLayer

const TimeCards := preload("res://Scripts/UI/TimeCards.gd")

@onready var animation_player: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	RogueRun.quit_run()   # back at the menu: any rogue run is over (its save stays)
	SaveManager.saving = false   # until a game is started from a time card
	PlayerManager.MainMenu = true
	AudioManager.take_carried_elevator_music()   # quit mid-ride: the elevator song must not follow to the menu
	load("res://Scripts/Elevator/ElevatorMusic.gd")._clear_carry()   # nor restart mid-song in the next game
	if OS.has_feature("web"):   # quitting a web build leaves a dead page - closing the tab is quitting
		$MainMenuFirstScreen/MarginContainer/VBoxContainer/QuitBtn.visible = false
	SettingsManager.MainMenuShader = $Shader
	if SettingsManager.settings.video.shader:
		$Shader.visible = true
	else:
		$Shader.visible = false
	PlayerManager.ResetPlayer()
	PlayerManager.Loop1 = false
	# the Loop 0 garage turns the killer off until the hood is opened: quitting
	# out before that left him standing still in the next game's opening
	SettingsManager.KillerDisabled = false
	AudioManager.play_music(AudioManager.MainMenuMusic)
	if PlayerManager.FirstOpen == true:
		animation_player.play("FadeIn")
		PlayerManager.FirstOpen = false
	else:
		$FadeColorRect.visible = false
		AudioManager.cancel_loop_sfx()
	_update_loop_buttons()

## Shows the Loop Select buttons the player has unlocked (all of them in dev
## mode). Runs when the menu opens and whenever Loop Select is shown - it
## used to run every frame.
func _update_loop_buttons() -> void:
	var box := $MainMenuSecondScreen/MarginContainer/VBoxContainer
	var dev: bool = PlayerManager.DevMode
	box.get_node("Loop1Btn").visible = dev or SettingsManager.Loop0Pass
	for btn: Variant in ["ParkingGarage", "OpeningCutscene", "New_Office", "TestParkingGarage"]:
		box.get_node(btn).visible = dev


func _on_start_btn_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	$MainMenuFirstScreen.visible = false
	_update_loop_buttons()
	$MainMenuSecondScreen.visible = true


func _on_quit_btn_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	GameState.quit_game()   # (unloads the level first - quitting straight out could crash)


func _on_settings_btn_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	$SettingsMenu.visible = true


func _on_loop_1_btn_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	AudioManager.cancel_music()
	PlayerManager.OpeningCutscene = false
	PlayerManager.Loop0 = false
	PlayerManager.Loop1 = true
	GameState.change_level("res://Levels/Fitted/Office_Fitted.tscn")
	PlayerManager.MainMenu = false


func _on_prev_screen_btn_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())


	$MainMenuSecondScreen.visible = false
	$MainMenuFirstScreen.visible = true


func _on_textured_parking_garage_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	AudioManager.cancel_music()
	PlayerManager.InAnimation = false
	PlayerManager.firstdialog = false
	GameState.change_level("res://Levels/Fitted/ParkingGarage_Fitted.tscn")
	PlayerManager.MainMenu = false

func _on_loop_0_pressed() -> void:
	PlayerManager.deaths = 0
	GameState.forget_notes()

	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	#deaths 0?
	PlayerManager.OpeningCutscene = true
	PlayerManager.Loop0 = false
	PlayerManager.Loop1 = false
	if PlayerManager.DevMode == true:
		PlayerManager.OpeningCutscene = false
		PlayerManager.Loop0 = true
		PlayerManager.Loop1 = false
		GameState.change_level("res://Levels/Fitted/Office_Fitted.tscn")
		PlayerManager.MainMenu = false
		AudioManager.cancel_music()
		return
	AudioManager.cancel_music()
	GameState.change_level("res://Levels/OpeningCutscene.tscn")
	PlayerManager.MainMenu = false

func _on_opening_cutscene_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	#deaths 0?
	PlayerManager.OpeningCutscene = true
	PlayerManager.Loop0 = false
	PlayerManager.Loop1 = false
	AudioManager.cancel_music()
	GameState.change_level("res://Levels/OpeningCutscene.tscn")


func _on_new_office_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	AudioManager.cancel_music()
	GameState.change_level("res://Levels/Greyboxing/Offices/New_Office.tscn")
	PlayerManager.MainMenu = false
	PlayerManager.firstdialog = false


## Play: pick a save slot, to carry on or start over.
func _on_play_btn_pressed() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	var cards: Control = TimeCards.menu()
	add_child(cards)
	move_child(cards, $SettingsMenu.get_index())   # under the fade and the screen shader
	$MainMenuFirstScreen.visible = false
	cards.closed.connect(func() -> void:
		cards.queue_free()
		$MainMenuFirstScreen.visible = true)
	cards.story_started.connect(func(n: int) -> void:
		SaveManager.use_slot(n)
		_on_new_game_btn_pressed())
	cards.rogue_started.connect(func(n: int) -> void:
		SaveManager.use_slot(n)
		AudioManager.cancel_music()
		RogueRun.start_run())
	cards.story_continued.connect(func(n: int) -> void:
		AudioManager.cancel_music()
		SaveManager.continue_story(n))
	cards.rogue_continued.connect(func(n: int) -> void:
		AudioManager.cancel_music()
		SaveManager.continue_rogue(n))

func _on_new_game_btn_pressed() -> void:
	SettingsManager.Loop0Pass = false
	SettingsManager.Loop1Pass = false
	GameState.forget_notes()
	PlayerManager.deaths = 0

	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	#deaths 0?
	PlayerManager.OpeningCutscene = true
	PlayerManager.Loop0 = false
	PlayerManager.Loop1 = false
	if PlayerManager.DevMode == true:
		PlayerManager.OpeningCutscene = false
		PlayerManager.Loop0 = true
		PlayerManager.Loop1 = false
		GameState.change_level("res://Levels/Fitted/Office_Fitted.tscn")
		PlayerManager.MainMenu = false
		AudioManager.cancel_music()
		return
	AudioManager.cancel_music()
	GameState.change_level("res://Levels/OpeningCutscene.tscn")
	PlayerManager.MainMenu = false


func _on_test_parking_garage_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	AudioManager.cancel_music()
	GameState.change_level("res://Levels/Dev/TestParkingGarage.tscn")
	PlayerManager.MainMenu = false
	PlayerManager.firstdialog = false


func _on_level_designing_pressed() -> void:
	#Button Click Noise
	AudioManager.play_sound(AudioManager.GetKeyPress())

	AudioManager.cancel_music()
	GameState.change_level("res://Levels/Dev/LevelDesigning.tscn")
	PlayerManager.MainMenu = false
	PlayerManager.firstdialog = false


## Review levels: copies of the levels at the sizes that look right together, and
## every model lined up at its true exported size.
func _on_fitted_office_pressed() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	AudioManager.cancel_music()
	PlayerManager.OpeningCutscene = false
	PlayerManager.Loop0 = true
	PlayerManager.Loop1 = false
	GameState.change_level("res://Levels/Fitted/Office_Fitted.tscn")
	PlayerManager.MainMenu = false


func _on_fitted_garage_pressed() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	AudioManager.cancel_music()
	PlayerManager.InAnimation = false
	PlayerManager.firstdialog = false
	GameState.change_level("res://Levels/Fitted/ParkingGarage_Fitted.tscn")
	PlayerManager.MainMenu = false


func _on_model_lineup_pressed() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	AudioManager.cancel_music()
	PlayerManager.InAnimation = false
	PlayerManager.firstdialog = false
	GameState.change_level("res://Levels/Review/ModelLineup.tscn")
	PlayerManager.MainMenu = false


func _on_shadow_lab_pressed() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	AudioManager.cancel_music()
	PlayerManager.InAnimation = false
	PlayerManager.firstdialog = false
	GameState.change_level("res://Levels/Review/ShadowLab.tscn")
	PlayerManager.MainMenu = false


func _on_shadow_office_pressed() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	AudioManager.cancel_music()
	PlayerManager.OpeningCutscene = false
	PlayerManager.Loop0 = true
	PlayerManager.Loop1 = false
	GameState.change_level("res://Levels/Fitted/Office_Shadows.tscn")
	PlayerManager.MainMenu = false


## Review level where everything is at its real size in metres (real-size player and killer).
func _on_real_size_pressed() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	AudioManager.cancel_music()
	PlayerManager.OpeningCutscene = false
	PlayerManager.Loop0 = false
	PlayerManager.Loop1 = false
	PlayerManager.firstdialog = false
	GameState.change_level("res://Levels/Review/RealSizeLevel.tscn")
	PlayerManager.MainMenu = false


## Test room for the fridge (AnimatedInteractable), searchable bins and the 5 m outline.
func _on_interactable_test_pressed() -> void:
	AudioManager.play_sound(AudioManager.GetKeyPress())
	AudioManager.cancel_music()
	PlayerManager.OpeningCutscene = false
	PlayerManager.Loop0 = false
	PlayerManager.Loop1 = false
	PlayerManager.firstdialog = false
	GameState.change_level("res://Levels/Review/InteractableTest.tscn")
	PlayerManager.MainMenu = false
