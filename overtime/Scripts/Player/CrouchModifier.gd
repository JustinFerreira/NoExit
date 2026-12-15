## No Exit
## Overtime Studios
## Crouch Modifier
## - Crouches a Mixamo body (MirrorBody.gd's) on top of whatever it's playing,
##   so standing and walking both have a crouch: the hips drop and the chest
##   leans in, the knees bend, and the feet stay where the animation has them.
## - `amount`: 0 standing - 1 fully down. The model faces +Z.

extends SkeletonModifier3D

## How far the hips drop and move back (parts of the leg's length).
const DROP := 0.5
const BACK := 0.22
## How far the chest leans in (radians); the head stays level.
const LEAN := 0.6

var amount := 0.0

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or amount <= 0.0:
		return
	var hips := sk.find_bone("mixamorig_Hips")
	var legs: Array = []
	for side: String in ["Left", "Right"]:
		var ids: Array = [sk.find_bone("mixamorig_%sUpLeg" % side), sk.find_bone("mixamorig_%sLeg" % side), sk.find_bone("mixamorig_%sFoot" % side)]
		var foot := sk.get_bone_global_pose(ids[2])
		var hip := sk.get_bone_global_pose(ids[0]).origin
		var knee := sk.get_bone_global_pose(ids[1]).origin
		legs.append({"ids": ids, "foot": foot, "bend": (knee - hip).slide((foot.origin - hip).normalized())})
	var first: Array = legs[0].ids
	var leg_length := sk.get_bone_rest(first[1]).origin.length() + sk.get_bone_rest(first[2]).origin.length()
	var pose := sk.get_bone_global_pose(hips)
	pose.origin += Vector3(0.0, -DROP, -BACK) * leg_length * amount
	sk.set_bone_global_pose(hips, pose)
	_turn(sk, sk.find_bone("mixamorig_Spine"), Quaternion(Vector3.RIGHT, LEAN * amount))
	_turn(sk, sk.find_bone("mixamorig_Neck"), Quaternion(Vector3.RIGHT, -LEAN * amount))
	for leg: Dictionary in legs:
		_bend_leg(sk, leg.ids, leg.foot, leg.bend)
	# the arms hang a little forward, not back along the leaning chest
	for side: String in ["Left", "Right"]:
		_turn(sk, sk.find_bone("mixamorig_%sArm" % side), Quaternion(Vector3.RIGHT, -LEAN * 1.4 * amount))

## Bends thigh and shin so the foot is back at `foot`. `bend` is where the
## animation has the knee, off the line from hip to foot.
func _bend_leg(sk: Skeleton3D, ids: Array, foot: Transform3D, bend: Vector3) -> void:
	var hip := sk.get_bone_global_pose(ids[0]).origin
	var knee := sk.get_bone_global_pose(ids[1]).origin
	var thigh := hip.distance_to(knee)
	var shin := sk.get_bone_rest(ids[2]).origin.length()
	var to := foot.origin - hip
	var dist := clampf(to.length(), absf(thigh - shin) + 0.01, thigh + shin - 0.01)
	var dir := to.normalized()
	# the knee keeps the way the animation bends it, and more and more forward
	var out := (bend + Vector3.BACK * thigh * amount).slide(dir)
	var along := (thigh * thigh - shin * shin + dist * dist) / (2.0 * dist)
	var new_knee := hip + dir * along + out.normalized() * sqrt(maxf(thigh * thigh - along * along, 0.0))
	_turn(sk, ids[0], Quaternion((knee - hip).normalized(), (new_knee - hip).normalized()))
	var ankle := sk.get_bone_global_pose(ids[2]).origin
	_turn(sk, ids[1], Quaternion((ankle - new_knee).normalized(), (hip + dir * dist - new_knee).normalized()))
	var pose := sk.get_bone_global_pose(ids[2])
	pose.basis = foot.basis
	sk.set_bone_global_pose(ids[2], pose)

## Turns a bone about its own joint, in the model's space.
func _turn(sk: Skeleton3D, bone: int, by: Quaternion) -> void:
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(by) * pose.basis
	sk.set_bone_global_pose(bone, pose)
