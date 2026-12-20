## No Exit
## Overtime Studios
## Head Look Modifier
## - Turns a Mixamo body's head (MirrorBody.gd's) to look where the player
##   looks, on top of whatever it's playing: the neck and head share the turn.
## - `yaw`: radians left (+) of the way the body faces. `pitch`: radians up
##   (+), like the camera's rotation.x. Both kept within what a neck can do.
##   The model faces +Z.

extends SkeletonModifier3D

const YAW_LIMIT := deg_to_rad(70.0)
const PITCH_UP := deg_to_rad(50.0)
const PITCH_DOWN := deg_to_rad(60.0)

var yaw := 0.0
var pitch := 0.0

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var turn := Quaternion(Vector3.UP, clampf(yaw, -YAW_LIMIT, YAW_LIMIT)) \
		* Quaternion(Vector3.RIGHT, -clampf(pitch, -PITCH_DOWN, PITCH_UP))
	var half := Quaternion.IDENTITY.slerp(turn, 0.5)
	for bone_name: String in ["mixamorig_Neck", "mixamorig_Head"]:
		var bone := sk.find_bone(bone_name)
		if bone < 0:
			continue
		var pose := sk.get_bone_global_pose(bone)
		pose.basis = Basis(half) * pose.basis
		sk.set_bone_global_pose(bone, pose)
