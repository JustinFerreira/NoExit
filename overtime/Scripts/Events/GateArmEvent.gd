## No Exit
## Overtime Studios
## Gate Arm Event (RARE - once per run, see GarageEvent)
## - One of the toll booth's boom arms lifts by itself, hangs there, and drops
##   back with a clunk. Put on each boom arm at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
## How far it lifts (degrees) and which local axis it pivots about.
@export var lift_degrees: float = 75.0
@export var pivot_axis: Vector3 = Vector3.BACK

func _init() -> void:
	tier = Tier.RARE
	kind = "gate_arm"
	min_killer_distance = 25.0

func _fire() -> void:
	var arm: Node3D = get_parent()
	if arm.has_meta("raised"):   # hot-wired open (GateHotwire): it stays up
		return
	var down := arm.transform.basis
	var arm_scale := down.get_scale()
	var q_down := down.get_rotation_quaternion()
	var q_up := raised(arm, lift_degrees, pivot_axis).get_rotation_quaternion()
	var at := func(q: Quaternion) -> Basis: return Basis(q) * Basis.from_scale(arm_scale)
	EventSounds.play_at(get_tree(), AudioManager.HoodOpen, arm.global_position, -4.0, 35.0, 0.8)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: arm.transform.basis = at.call(q_down.slerp(q_up, t)), 0.0, 1.0, 1.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(3.0)
	tw.tween_method(func(t: float) -> void: arm.transform.basis = at.call(q_up.slerp(q_down, t)), 0.0, 1.0, 0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	arm.transform.basis = down
	EventSounds.play_at(get_tree(), AudioManager.Thud4, arm.global_position, 0.0, 35.0)

## The arm's local basis lifted by `degrees` about `axis` - whichever way
## raises its far end (it may stick out either way). Keeps its scale.
static func raised(arm: Node3D, degrees: float = 75.0, axis: Vector3 = Vector3.BACK) -> Basis:
	var down := arm.transform.basis
	var angle := deg_to_rad(degrees)
	var far := _far_end(arm) - arm.global_position
	var axis_world := (arm.global_basis * axis).normalized()
	if far.rotated(axis_world, angle).y < far.y:
		angle = -angle
	# (the arm model is scaled: turn its rotation only, keep its scale)
	var q_up := (Basis(down.get_rotation_quaternion()) * Basis(axis, angle)).get_rotation_quaternion()
	return Basis(q_up) * Basis.from_scale(down.get_scale())

## The middle of the arm's meshes (world) - away from its pivot.
static func _far_end(arm: Node3D) -> Vector3:
	var box := world_box(arm)
	return box.get_center() if box.has_volume() else arm.global_position + arm.global_basis.x

## The box round all of a node's meshes (world; empty if it has none).
static func world_box(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		var b: AABB = m.global_transform * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
