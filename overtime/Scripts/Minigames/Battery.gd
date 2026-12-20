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

## Maze layouts for the spots to avoid. Each wall is [x0, z0, x1, z1] in
## battery-local units for the right half; the left half is picked on its own
## and mirrored, so every right/left pair is a maze. tests/battery_mazes.gd
## checks every pair can be solved and keeps clear of both wire starts.
const LAYOUTS := [
	[[8, 8.6, 10.5, 23], [6.5, -9.5, 25, -7]],
	[[14, 15, 17, 18], [24, 17, 27, 23], [4, 14, 7, 17], [14, -12, 17, -9], [26, -17, 29, -14], [4, -14, 7, -11], [31, -10, 34, -7]],
	[[0, 0, 1.25, 8.6], [0, 19, 1.25, 23], [0, -21, 1.25, -12], [13, -8, 24, -5.5], [13, 15, 24, 17.5]],
	[[15, -4, 18, -1], [15, 12, 18, 15], [30, -14, 33, -11], [8, -16, 11, -13], [22, 16, 25, 19]],
	[[5, -6, 20, -3.5], [30, -21, 32.5, -8], [18, 15, 37, 17.5]],
]
## Each wall is built this much smaller on every side (wider paths), but
## never thinner than 1.
const INSET := 1.0
## Wall height span, battery-local: covers the height the wires are held at.
const WALL_Y := Vector2(-5.0, 25.0)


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
	# the scene's modelled zones give way to a random maze
	for old in get_tree().get_nodes_in_group("resetzone"):
		old.remove_from_group("resetzone")
		old.queue_free()
	for wall: Array in walls(LAYOUTS.pick_random(), LAYOUTS.pick_random()):
		_add_wall(wall, faint)
	AnimationManager.PositiveBatteryResetZone.material_override = faint
	AnimationManager.NegativeBatteryResetZone.material_override = faint


	AnimationManager.PositiveBatteryFlash = $PositiveBattery/PositiveBatteryFlash
	AnimationManager.NegativeBatteryFlash = $NegativeBattery/NegativeBatteryFlash
	AnimationManager.loop_animation($PositiveBatteryFlashAnimationPlayer, "PositiveBatteryFlash")
	AnimationManager.loop_animation($NegativeBatteryFlashAnimationPlayer, "NegativeBatteryFlash")

	#giving the player battery itself so the player interactions work properly
	PlayerManager.Battery = self


## The walls as built: the right half's layout and the left half's mirrored,
## each trimmed by INSET.
static func walls(right: Array, left: Array) -> Array:
	var out := []
	for side in [1, -1]:
		for w: Array in (right if side == 1 else left):
			var x := clampf((w[2] - w[0] - 1.0) / 2.0, 0.0, INSET)
			var z := clampf((w[3] - w[1] - 1.0) / 2.0, 0.0, INSET)
			var r := [w[0] + x, w[1] + z, w[2] - x, w[3] - z]
			out.append(r if side == 1 else [-r[2], r[1], -r[0], r[3]])
	return out


## One maze wall: a hidden box the wires get knocked back from.
func _add_wall(r: Array, mat: Material) -> void:
	var size := Vector3(r[2] - r[0], WALL_Y.y - WALL_Y.x, r[3] - r[1])
	var body := StaticBody3D.new()
	body.add_to_group("battery_minigame")
	body.add_to_group("resetzone")
	body.position = Vector3((r[0] + r[2]) / 2.0, (WALL_Y.x + WALL_Y.y) / 2.0, (r[1] + r[3]) / 2.0)
	body.visible = false
	var mesh := MeshInstance3D.new()
	mesh.name = "MeshInstance3D"
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = mat
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	body.add_child(mesh)
	body.add_child(col)
	add_child(body)
	AnimationManager.ResetZones.append(body)
