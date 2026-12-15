## No Exit
## Overtime Studios
## Far objects test
## - FarObjects hides a small object sooner than a big one, nothing further than
##   the fog, and leaves alone what is hidden, has a skeleton or has a range.
## - Run from the overtime folder:
##     godot --headless -s tests/far_objects.gd
##   Prints each failure; exits 1 if any failed, 0 if all passed.

extends SceneTree

var _failed := 0

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)

func _box(level: Node3D, size: float) -> MeshInstance3D:
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()   # 1 unit a side, scaled like the level's props
	level.add_child(box)
	box.scale = Vector3.ONE * size
	return box

func _run() -> void:
	var far := load("res://Scripts/Environment/FarObjects.gd")
	var level := Node3D.new()
	root.add_child(level)
	var small := _box(level, 0.05)
	var big := _box(level, 10.0)
	var hidden := _box(level, 1.0)
	hidden.hide()
	var skinned := _box(level, 1.0)
	skinned.skin = Skin.new()
	var ranged := _box(level, 1.0)
	ranged.visibility_range_end = 8.0
	far.attach(level, 45.0)
	_check(small.visibility_range_end > 10.0 and small.visibility_range_end < 15.0, "small object's range is %s" % small.visibility_range_end)
	_check(is_equal_approx(big.visibility_range_end, 45.0 + sqrt(300.0) / 2.0), "big object goes when its near side is in the fog")
	_check(hidden.visibility_range_end == 0.0, "hidden object is left alone")
	_check(skinned.visibility_range_end == 0.0, "skinned object is left alone")
	_check(ranged.visibility_range_end == 8.0, "an object's own range is kept")
	level.free()
	print("far_objects: ", "ok" if _failed == 0 else "%d failed" % _failed)
	root.get_node("GameState").quit_game(1 if _failed else 0)
