## No Exit
## Overtime Studios
## Head look test
## - The player's mirror body (MirrorBody.gd) turns its head to look where the
##   camera looks: up, down and to the side within a neck's limits, the body
##   following once the head can't turn further.
## - Run from the overtime folder:
##     godot --headless -s tests/head_look.gd
##   Prints each failure; exits 1 if any failed, 0 if all passed. Add
##   `-- <folder>` (and drop --headless) to save a picture of the player
##   looking up at a garage safety mirror there.

extends SceneTree

var _failed := 0

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)

func _run() -> void:
	var rr := root.get_node("RogueRun")
	var pm := root.get_node("PlayerManager")
	rr.active = true
	pm.OpeningCutscene = false
	pm.Loop0 = false
	change_scene_to_file("res://Levels/Fitted/ParkingGarage_Fitted.tscn")
	for i in 600:
		await process_frame
	var p: Variant = pm.player
	load("res://Scripts/Office/Mirror.gd")._show_body(true)
	var body: Node3D = p.get_node("MirrorBody")
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var head := sk.find_bone("mixamorig_Head")
	var cam: Camera3D = p.camera
	var yaw0: float = p.get_look_yaw()

	# the head's own forward axis, from a level look straight ahead
	await _look(p, yaw0, 0.0)
	var face := _head_basis(sk, head).inverse() * body.global_basis.z.normalized()

	for c: Array in [[0.0, 0.5], [0.0, -0.6], [0.8, 0.0], [-0.7, 0.3], [2.5, 0.2]]:
		await _look(p, yaw0 + c[0], c[1])
		var seen := (_head_basis(sk, head) * face).normalized()
		var want := -cam.global_basis.z.normalized()
		var off := rad_to_deg(seen.angle_to(want))
		_check(off < 10.0, "turn %s up %s: head looks %.1f deg off the camera" % [c[0], c[1], off])
	# looking far up, the head stops at its limit instead of snapping back
	await _look(p, yaw0, deg_to_rad(60.0))
	var up := rad_to_deg(asin(clampf((_head_basis(sk, head) * face).normalized().y, -1.0, 1.0)))
	_check(up > 40.0 and up < 56.0, "looking 60 up, head pitched %.1f deg" % up)

	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and DisplayServer.get_name() != "headless":
		await _mirror_shot(p, args[0])
	print("head_look: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)

func _look(p: Variant, world_yaw: float, pitch: float) -> void:
	p.set_look_yaw(world_yaw)
	p.camera.rotation.x = pitch
	for i in 20:
		await process_frame
	# modified poses (the head turn) are only there right after the update
	await p.get_node("MirrorBody").find_children("*", "Skeleton3D", true, false)[0].skeleton_updated

func _head_basis(sk: Skeleton3D, bone: int) -> Basis:
	return (sk.global_basis * sk.get_bone_global_pose(bone).basis).orthonormalized()

## Stands the player in front of the nearest safety mirror, looking up at it.
func _mirror_shot(p: Variant, folder: String) -> void:
	var cm: Script = load("res://Scripts/Environment/ConvexMirror.gd")
	var best: Node3D = null
	for n in root.find_children("*", "Node3D", true, false):
		if n.get_script() == cm and (best == null or n.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = n
	if best == null:
		_check(false, "no safety mirror found")
		return
	var glass: MeshInstance3D = best.get("_dome")
	var dome: Vector3 = glass.global_transform * best.get("_apex_local")
	var out: Vector3 = (glass.global_basis * Vector3.UP).normalized()
	out.y = 0.0
	var spot := dome + out.normalized() * 2.2
	# down onto the floor under the mirror
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * 10.0, 1, [p.get_rid()]))
	if hit:
		spot = hit.position
	p.global_position = spot
	p.velocity = Vector3.ZERO
	for i in 10:
		await process_frame
	var d: Vector3 = dome - p.camera.global_position
	await _look(p, atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	p.camera.fov = 20.0   # zoomed in on the glass, a little below its middle where the body shows
	p.camera.rotation.x -= deg_to_rad(5.0)
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(folder + "/head_look_mirror.png")
