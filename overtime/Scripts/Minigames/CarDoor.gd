## No Exit
## Overtime Studios
## Last updated 1/19/26 by Justin Ferreira
## CarDoor Script
## - The CarDoor script controls the interaction
## between the player and the door controling
## its anmations and sounds.
## Also controling if the player is in the car or not

extends Interactable

var unlocked: bool = false

func _ready() -> void:
	super._ready()
	AnimationManager.DoorFlash = self
	#Should be fixed?
	if PlayerManager.Loop0:
		SettingsManager.KillerDisabled = true
	#animation players assocaited with car door
	AnimationManager.GetInCarAnimationPlayer = $"../../GetInCarAnimationPlayer"

	AnimationManager.ActivateGetInCarAnimationPlayer()

	AnimationManager.CarInteractRay = $"../../Head/Car_Cam/InteractRay"
	AnimationManager.CarHead = $"../../Head"
	CameraManager.CarCamera = $"../../Head/Car_Cam"

	if PlayerManager.OpeningCutscene:
		return

func _on_interacted(_body: Variant) -> void:
	# getting in with a killer right there: it gets them first
	if not PlayerManager.player.Incar and _killer_catches():
		return
	#(Event Manager function for car door interaction?)
	#First time entering the car
	if unlocked == false:
		#check for keys? currently un-needed feature which is being talked about
		if PlayerManager.has_item("Car Keys") && unlocked == false:
			UiManager.set_cursor_visible(false)
			AnimationManager.HoodCollision.call_deferred("set_disabled", true)
			#car door open sound
			AudioManager.play_sound(AudioManager.CarDoorOpen)
			#switching off player interact ray, collision, and gravity

			#Event Manager?
			#Event Manager?
			PlayerManager.player.interact_ray.enabled = false
			PlayerManager.player.AREA3D.monitoring = false
			PlayerManager.player.AREA3D.monitorable = false
			PlayerManager.player.COLLISIONSHAPE3D.disabled = true
			PlayerManager.player.gravity = false
			#car entering turns on to show the direction of animation
			#unlocked is true for no real reason unless playyer can forget keys which is being talked about

			#Event Manager?
			#Event Manager?
			AnimationManager.CarEntering = true
			unlocked = true
			PlayerManager.player.head = $"../../Head"
			PlayerManager.player.camera = CameraManager.CarCamera
			PlayerManager.player.interact_ray = $"../../Head/Car_Cam/InteractRay"
			PlayerManager.player.interact_ray.enabled = false
			PlayerManager.player.TbobON = false
			CameraManager.CarCamera.current = true
			PlayerManager.InAnimation = true
			#open door animation
			AnimationManager.GetInCarAnimationPlayer.play("GettinginCar")

			#Event Manager?
			#Event Manager?
		else:
			#doesnt happen ever
			#Play Car locked noise
			AudioManager.play_sound(AudioManager.CarDoorLocked)
			PlayerManager.CharacterDialog(EventManager.forgot_keys)
			pass
	#Exiting car
	elif PlayerManager.player.Incar == true:
		UiManager.set_cursor_visible(false)
		AnimationManager.HoodCollision.call_deferred("set_disabled", false)
		#car entering turns off to show the direction of animation
		AnimationManager.CarEntering = false
		#turn off player interact ray
		PlayerManager.player.interact_ray.enabled = false
		AnimationManager.GetInCarAnimationPlayer.play_backwards("GettinginCar")
		#car door open sound
		AudioManager.play_sound(AudioManager.CarDoorOpen)
	#Entering Car after Unlocked
	elif PlayerManager.player.Incar == false && unlocked == true:
		UiManager.set_cursor_visible(false)
		AnimationManager.HoodCollision.call_deferred("set_disabled", true)
		#car door open sound
		AudioManager.play_sound(AudioManager.CarDoorOpen)

		#Event Manager?
		#Event Manager?
		PlayerManager.player.interact_ray.enabled = false
		PlayerManager.player.AREA3D.monitoring = false
		PlayerManager.player.AREA3D.monitorable = false
		PlayerManager.player.COLLISIONSHAPE3D.disabled = true
		PlayerManager.player.gravity = false
		#car entering turns on to show the direction of animation
		#unlocked is true for no real reason unless playyer can forget keys which is being talked about

		#Event Manager?
		#Event Manager?
		AnimationManager.CarEntering = true
		unlocked = true
		PlayerManager.player.head = $"../../Head"
		PlayerManager.player.camera = CameraManager.CarCamera
		PlayerManager.player.interact_ray = $"../../Head/Car_Cam/InteractRay"
		PlayerManager.player.interact_ray.enabled = false
		PlayerManager.player.TbobON = false
		CameraManager.CarCamera.current = true

		PlayerManager.InAnimation = true
		#car entering turns on to show the direction of animation
		AnimationManager.CarEntering = true
		AnimationManager.GetInCarAnimationPlayer.play("GettinginCar")

# Example usage in a script attached to a MeshInstance

## Getting in with a killer close by (CAR_CATCH_RANGE, and allowed to kill -
## RogueRun.kill_allowed): it catches the player instead - the door never
## opens. Returns true if it did.
const CAR_CATCH_RANGE := 9.0
func _killer_catches() -> bool:
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p) or PlayerManager.dying or not RogueRun.kill_allowed() or PlayerManager.shield_protected():
		return false
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e.has_method("kill") or not e.can_kill_player or e.killing:
			continue
		if e.has_method("is_stunned") and e.is_stunned():
			continue   # staggered (a shield, or they broke free): no grab
		if e.global_position.distance_to(p.global_position) <= CAR_CATCH_RANGE:
			AudioManager.cancel_loop_sfx()
			# it runs round to them and grabs them there (Enemy.rush_player) -
			# a kill() from here would slide it straight through the car
			if e.has_method("rush_player"):
				e.rush_player()
			else:
				e.kill()
			return true
	return false
