## No Exit
## Overtime Studios
## Pause Menu
## - Both pause menus (the normal one and the dev one): resume, settings,
##   journal, quit, and the dev tools (free roam, shadows, visibility...).

extends Control

## Dark backdrop behind the menu (both pause menus): dims the frozen game,
## darker toward the edges so the menu stands out.
const DIM_SHADER := """
shader_type canvas_item;
uniform float center_alpha = 0.78;
uniform float edge_alpha = 0.93;
void fragment() {
	float d = distance(UV, vec2(0.5)) * 1.41421;
	// * COLOR.a keeps the node's fade (modulate) - without it the fade did nothing.
	COLOR = vec4(0.0, 0.0, 0.0, mix(center_alpha, edge_alpha, smoothstep(0.2, 1.0, d)) * COLOR.a);
}
"""
var _dim: ColorRect
var _dim_tween: Tween

## Eased fade of the dark backdrop (runs while the game is paused).
func _fade_dim(to: float, time: float) -> void:
	if _dim_tween and _dim_tween.is_valid():
		_dim_tween.kill()
	_dim_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_dim_tween.tween_property(_dim, "modulate:a", to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if to <= 0.0:
		_dim_tween.tween_callback(func() -> void: _dim.visible = false)

func _ready() -> void:
	$AnimationPlayer.play("RESET")
	var quit := find_child("QuitBtn")
	if quit and OS.has_feature("web"):   # quitting a web build leaves a dead page (Main Menu is right there)
		quit.visible = false
	_dim = ColorRect.new()
	_dim.name = name + "Dim"   # sits beside this menu (one per pause menu)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = DIM_SHADER
	_dim.material = mat
	_dim.modulate.a = 0.0
	_dim.visible = false
	# Next to the menu, not inside it: the menu's Unpause animation hides the
	# whole menu after 0.3s, which used to cut the fade-out off abruptly.
	_attach_dim.call_deferred()
	if has_node("PanelContainer2/VBoxContainer"):
		# the dev menu's pages, flipped through with arrows (DevPages)
		var dev_pages := Node.new()
		dev_pages.name = "DevPages"
		dev_pages.set_script(load("res://Scripts/UI/DevPages.gd"))
		add_child(dev_pages)
		dev_pages.setup(self)

## Puts the backdrop just behind this menu (deferred - the parent is still
## setting up its children during _ready).
func _attach_dim() -> void:
	var parent := get_parent()
	parent.add_child(_dim)
	parent.move_child(_dim, get_index())

## resume
## Closes the pause menu. UiManager puts the game back exactly how it was
## when it paused (mouse, crosshair, dialog, minigame state).
func resume() -> void:
	$AnimationPlayer.play("Unpause")
	# A slow, soft fade back to the game.
	_fade_dim(0.0, 0.7)
	$SettingsMenu.visible = false
	UiManager.close_screen("pause")

## Esc closes the menu. (The dev menu does this through its Resume button's
## shortcut; the regular menu has no Resume button.) The settings menu
## handles its own Esc first.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not UiManager.is_open("pause") or has_node("PanelContainer/VBoxContainer/ResumeBtn"):
		return
	if event.is_action_pressed("ui_cancel") and not $SettingsMenu.visible:
		AudioManager.play_sound(AudioManager.GetKeyPress())
		resume()
		get_viewport().set_input_as_handled()

## pause
## Freezes the game and shows this menu (UiManager hides the HUD/dialog).
func pause() -> void:
	if UiManager.is_open("pause"):
		return
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())
	UiManager.open_screen("pause")
	var killer_btn: CheckBox = get_node_or_null("PanelContainer2/VBoxContainer/DisableKillerBtn")
	if killer_btn:
		killer_btn.set_pressed_no_signal(SettingsManager.DevEnemiesOff)
	$AnimationPlayer.play("Pause")
	_dim.visible = true
	_fade_dim(1.0, 0.45)

func _on_resume_btn_pressed() -> void:
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())

	resume()
	$SettingsMenu.visible = false


func _on_restart_btn_pressed() -> void:
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())

	resume()
	PlayerManager.ResetPlayer()
	GameState.change_level(get_tree().current_scene.scene_file_path)


func _on_quit_btn_pressed() -> void:
	GameState.quit_game()   # (unloads the level first - quitting straight out could crash)


func _on_settings_btn_pressed() -> void:
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())

	if PlayerManager.DevMode:
		pass
	$SettingsMenu.visible = true


func _on_main_menu_btn_pressed() -> void:
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())

	get_tree().paused = false
	GameState.change_level("res://Menus/MainMenu.tscn")


func _on_disable_killer_btn_toggled(toggled_on: bool) -> void:
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())

	SettingsManager.DevEnemiesOff = toggled_on


func _on_dev_tools_btn_pressed() -> void:
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())

	$PanelContainer.visible = false
	$PanelContainer2.visible = true


func _on_backto_screen_1_pressed() -> void:
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())

	$PanelContainer.visible = true
	$PanelContainer2.visible = false


func _on_free_roam_btn_toggled(toggled_on: bool) -> void:
	#Button clikc sound
	AudioManager.play_sound(AudioManager.GetKeyPress())

	PlayerManager.FreeRoam = toggled_on
	if PlayerManager.FreeRoam:
		PlayerManager.player.enter_free_roam_mode()
	else:
		PlayerManager.player.exit_free_roam_mode()


func _on_player_visible_btn_toggled(toggled_on: bool) -> void:
	PlayerManager.player.visible = toggled_on



func _on_cursor_visible_toggled(toggled_on: bool) -> void:
	PlayerManager.CursorInvisible = toggled_on
	UiManager.refresh_cursor()
