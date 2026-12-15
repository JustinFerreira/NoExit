## No Exit
## Overtime Studios
## Last updated  5/4/26 by Justin Ferreira
## Battery Script
## - This script is attached to the Battery
## for the battery minigame this script changes
## saves the battery instance into the playermanager
## so it can be used across other scripts and
## it changes the look of the battery as you progress
## in the minigame

extends MeshInstance3D

## How big the spots to avoid are, next to how they're modelled.
const ZONE_SIZE := 0.7


func _ready() -> void:
	#set up flashing for positive and negative zone of battery
	#also setting up reset zones so visibilty for them can be toggled
	AnimationManager.PositiveBatteryResetZone = $PositiveBattery/MeshInstance3D
	AnimationManager.NegativeBatteryResetZone = $NegativeBattery/MeshInstance3D
	AnimationManager.ResetZones.clear()
	var faint := StandardMaterial3D.new()
	faint.albedo_color = Color(1, 1, 1, 0.45)
	faint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	faint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for Resetzone in get_tree().get_nodes_in_group("resetzone"):
		AnimationManager.ResetZones.append(Resetzone)
		# smaller than they're modelled, for wider gaps to steer the wires through
		Resetzone.scale *= ZONE_SIZE
		Resetzone.get_node("MeshInstance3D").material_override = faint
	AnimationManager.PositiveBatteryResetZone.material_override = faint
	AnimationManager.NegativeBatteryResetZone.material_override = faint


	AnimationManager.PositiveBatteryFlash = $PositiveBattery/PositiveBatteryFlash
	AnimationManager.NegativeBatteryFlash = $NegativeBattery/NegativeBatteryFlash
	AnimationManager.loop_animation($PositiveBatteryFlashAnimationPlayer, "PositiveBatteryFlash")
	AnimationManager.loop_animation($NegativeBatteryFlashAnimationPlayer, "NegativeBatteryFlash")

	#giving the player battery itself so the player interactions work properly
	PlayerManager.Battery = self
