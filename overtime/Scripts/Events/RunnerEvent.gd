## No Exit
## Overtime Studios
## Runner Event (RARE - once per run, see GarageEvent)
## - Someone runs across the garage in front of the player: they come in from
##   just off the side of the player's view (SPAWN distance) and run across
##   it to the other side, then on through the garage. Once the player has
##   seen them and they're out of view, they're gone. If the killer sees them
##   he goes after them and kills them (RunnerFigure).
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const RunnerFigure = preload("res://Scripts/Events/RunnerFigure.gd")
## How far from the player they start (garage units).
const SPAWN := Vector2(13.0, 22.0)

func _init() -> void:
	tier = Tier.RARE
	kind = "runner"
	weight = 1.0

## The run can_fire found (used by _fire, a frame later).
var _run := {}

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	_run = _find_run()
	return not _run.is_empty()

## {from, to}: from just off one side of the view to the other side.
func _find_run() -> Dictionary:
	var p: Variant = PlayerManager.player
	var cam := VanishWhenUnseen.view_camera(get_tree())
	if not is_instance_valid(p) or cam == null:
		return {}
	var fwd: Vector3 = -cam.global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return {}
	fwd = fwd.normalized()
	var map_rid: RID = p.get_world_3d().navigation_map
	var half_fov := atan(tan(deg_to_rad(cam.fov) * 0.5) * cam.get_viewport().get_visible_rect().size.aspect())
	half_fov = minf(half_fov, deg_to_rad(75.0))
	for i in 16:
		var side := 1.0 if randf() < 0.5 else -1.0
		var off := (half_fov + deg_to_rad(randf_range(8.0, 25.0))) * side
		var dist := randf_range(SPAWN.x, SPAWN.y)
		var want: Vector3 = p.global_position + fwd.rotated(Vector3.UP, off) * dist
		var from := NavigationServer3D.map_get_closest_point(map_rid, want)
		if from.distance_to(want) > 3.0 or absf(from.y - p.global_position.y) > 1.5:
			continue
		if VanishWhenUnseen.can_see(get_tree(), from + Vector3.UP * 1.6) or VanishWhenUnseen.can_see(get_tree(), from + Vector3.UP * 2.8):
			continue   # they'd pop up in view
		# across to the other side, through the middle of the view
		var to_want: Vector3 = p.global_position + fwd.rotated(Vector3.UP, -off * 0.9) * dist
		var to := NavigationServer3D.map_get_closest_point(map_rid, to_want)
		if to.distance_to(to_want) > 4.0 or absf(to.y - p.global_position.y) > 1.5:
			continue
		var mid := (from + to) * 0.5 + Vector3.UP * 1.6
		if not VanishWhenUnseen.in_line_of_sight(get_tree(), mid):
			continue
		return {"from": from, "to": to}
	return {}

func _fire() -> void:
	var run := _run if not _run.is_empty() else _find_run()
	_run = {}
	if run.is_empty() or get_tree().current_scene == null:
		return
	var r := Node3D.new()
	r.set_script(RunnerFigure)
	r.name = "Runner"
	r.goal = run.to
	r.position = run.from   # (before _ready, which plans the path from here)
	get_tree().current_scene.add_child(r)
	r.global_position = run.from
	GameLog.event("EVENT", "runner across the garage")
