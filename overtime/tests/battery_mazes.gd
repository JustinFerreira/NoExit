## Battery minigame mazes: every layout can be solved by both wires,
## no wall sits on top of a wire's start, and the garage builds a maze.
## Run: godot --headless --path . -s tests/battery_mazes.gd
extends SceneTree

const R := 2.0        # wire reach (BatteryWire.HIT + margin), battery-local units
const CLEAR := 9.5    # room left around each wire start
const FIELD := Rect2(-37, -21, 74, 44)   # what the hood camera shows (x, z)
const STEP := 0.5

var fails := 0


func _initialize() -> void:
	var PlayerManager := root.get_node("PlayerManager")
	var AnimationManager := root.get_node("AnimationManager")
	root.get_node("RogueRun").active = true
	PlayerManager.OpeningCutscene = false
	PlayerManager.Loop0 = false
	change_scene_to_file("res://Levels/Fitted/ParkingGarage_Fitted.tscn")
	for i in 600:
		await process_frame
	var bat: Node3D = PlayerManager.Battery
	var hit: CollisionShape3D = PlayerManager.PositiveWire.get_node("Area3D/CollisionShape3D2")
	var reach: float = hit.shape.get_debug_mesh().get_aabb().size.x * 0.5 / bat.global_basis.get_scale().x
	check(reach <= R, "wire hitbox reach %.1f fits R" % reach)
	var walls := get_nodes_in_group("resetzone")
	check(walls.size() > 0 and walls.size() == AnimationManager.ResetZones.size(), "garage built a maze (%d walls)" % walls.size())
	var to_bat: Transform3D = bat.global_transform.affine_inverse()
	var pos_t := box(to_bat, bat.get_node("PositiveBattery/MeshInstance3D"))
	var neg_t := box(to_bat, bat.get_node("NegativeBattery/MeshInstance3D"))
	var pos_s := flat(to_bat * PlayerManager.PositiveWire.global_position)
	var neg_s := flat(to_bat * PlayerManager.NegativeWire.global_position)
	var script: GDScript = load("res://Scripts/Minigames/Battery.gd")
	var n: int = script.LAYOUTS.size()
	check(n >= 5, "%d layouts, %d mazes" % [n, n * n])
	for k in n * n:   # every right half with every left half
		var i := "%d/%d" % [k / n, k % n]
		var rects: Array[Rect2] = []
		for w: Array in script.walls(script.LAYOUTS[k / n], script.LAYOUTS[k % n]):
			rects.append(Rect2(w[0], w[1], w[2] - w[0], w[3] - w[1]))
		for s in [pos_s, neg_s]:
			check(rects.all(func(r: Rect2) -> bool: return not near(s, r, CLEAR)), "layout %s clear of start %s" % [i, s])
		check(solvable(rects, pos_s, pos_t, neg_t, neg_s), "layout %s: positive wire can reach its terminal" % i)
		check(solvable(rects, neg_s, neg_t, pos_t, pos_s), "layout %s: negative wire can reach its terminal" % i)
	print("battery_mazes: %s" % ("FAIL (%d)" % fails if fails else "ok"))
	quit(1 if fails else 0)


func box(to_bat: Transform3D, mesh: MeshInstance3D) -> Rect2:
	var a: AABB = to_bat * mesh.global_transform * mesh.get_aabb()
	return Rect2(a.position.x, a.position.z, a.size.x, a.size.z)


func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Does a circle of radius r at p touch rect b?
func near(p: Vector2, b: Rect2, r: float) -> bool:
	return p.distance_to(p.clamp(b.position, b.end)) < r


## Breadth-first walk of the wire's circle from start to its own terminal,
## steering clear of the walls, the wrong terminal and the other wire.
func solvable(rects: Array[Rect2], start: Vector2, own: Rect2, bad: Rect2, other: Vector2) -> bool:
	var seen := {Vector2i(start / STEP): true}
	var queue: Array[Vector2] = [start]
	while not queue.is_empty():
		var p: Vector2 = queue.pop_front()
		if near(p, own, R):
			return true
		for d in [Vector2(STEP, 0), Vector2(-STEP, 0), Vector2(0, STEP), Vector2(0, -STEP)]:
			var n: Vector2 = p + d
			var k := Vector2i((n / STEP).round())
			if seen.has(k) or not FIELD.has_point(n):
				continue
			seen[k] = true
			if near(n, bad, R) or n.distance_to(other) < 2 * R or rects.any(func(r: Rect2) -> bool: return near(n, r, R)):
				continue
			queue.append(n)
	return false


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("  ok   " if ok else "  FAIL ") + what)
