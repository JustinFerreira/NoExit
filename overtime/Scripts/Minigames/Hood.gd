## No Exit
## Overtime Studios
## Last updated 2/14/26 by Justin Ferreira
## Hood Script
## - This script controls the interactable object
## Hood on the car and setting up of the Battery Minigame
## this also plays the opening of the hood animation
## this is only active when player has battery

extends Interactable

## Holds state of gas tank for animation
var open: bool = false

func _ready() -> void:
	super._ready()
	is_interactable = false
	# allowing access to self in later scipts
	AnimationManager.HoodFlash = self
	AnimationManager.HoodAnimationPlayer = $"../../HoodAnimationPlayer"
	AnimationManager.HoodCollision = $HoodCollisionShape3D
	AnimationManager.CarCollision = $"../../Body/StaticBody3D/CollisionShape3D"
	AnimationManager.ActivateHoodAnimationPlayer()
	#Fix with EventManager so that this is only the case after first interacting with inside of car before doing this


func _on_interacted(_body: Variant) -> void:
	AnimationManager.HoodCollision = $HoodCollisionShape3D
	AnimationManager.CarCollision = $"../../Body/StaticBody3D/CollisionShape3D"
	AnimationManager.HoodCollision.call_deferred("set_disabled", true)
	AnimationManager.CarCollision.call_deferred("set_disabled", true)
	if not open:
		AnimationManager.HoodAnimationPlayer.play("Hood")
		AudioManager.play_sound(AudioManager.HoodOpen)
		open = true


	if not PlayerManager.Loop0:
		pass
	PlayerManager.Hood = self

	#EventManager? is this needed?
	PlayerManager.gotBattery = false

	$"../../HoodCam".current = true
	# no outline on the hood while looking into it (leave_battery_game brings it back)
	set_outline_blocked(true)

	if PlayerManager.Loop0:
		#dialog for no battery in car
		PlayerManager.CharacterDialog(EventManager.loop0_hood_no_battery)
		#turn off player controls
		PlayerManager.InAnimation = true
		#turn off sound effects (need fix)
		AudioManager.cancel_loop_sfx()
		#turn killer back on
		AudioManager.play_sound(AudioManager.GetBassStinger())
		SettingsManager.KillerDisabled = false
		#get killer to designated area
		PlayerManager.teleportEnemy = true
		UiManager.set_cursor_visible(false)

	#Fix with EventManager? or LoopManager
	if not PlayerManager.Loop0:
		AnimationManager.HoodCollision.disabled = true
		AnimationManager.CarCollision.disabled = true
		var panel: Control = $"../../HoodCam/HoodGame"
		if panel.get_child_count() == 0:
			panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			UiManager.minigame_text(panel, "Drag the flashing wire to the flashing red spot - keep off the white")
		UiManager.register_panel("hood", panel)
		UiManager.show_panel("hood", true)
		PlayerManager.minigameThree = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		PlayerManager.MiniGameModeOn()


