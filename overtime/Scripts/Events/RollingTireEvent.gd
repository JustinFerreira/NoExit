## No Exit
## Overtime Studios
## Rolling Tire Event (COMMON - see GarageEvent)
## - A loose tire rolls out from beside one parked car, across the lane in
##   front of the player, to another car - nobody pushed it. It slows,
##   wobbles and falls over with a thud, and once the player looks away it's
##   gone (VanishWhenUnseen).
## - Picks two parked cars near the player (CAR_RANGE) with a clear run
##   between them (APART metres apart) that crosses the player's view.
## - Just a model (no body). Put on some of the ceiling lights at load
##   (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const TIRE_MESH := preload("res://Assets/Environments/Garage/Cars/M_SpareTire_Unwrapped.obj")
const TIRE_MAT := preload("res://Assets/Materials/Tire.tres")
const THUD := preload("res://Assets/Audio/SFX/thud4.wav")

## Tire radius (garage units - the level is about 1.8x real size).
const RADIUS := 0.6
## Cars this far from the player (units).
const CAR_RANGE := Vector2(5.0, 26.0)
## The two cars this far apart.
const APART := Vector2(7.5, 26.0)
## Rolling speed (units a second).
const SPEED := 3.2

func _init() -> void:
	tier = Tier.COMMON
	kind = "rolling_tire"
	kind_cooldown = 150.0
	weight = 0.8

## The run can_fire found (used by _fire, a frame later).
var _run := {}

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	_run = _find_run()
	return not _run.is_empty()

## Parked cars (the level's "Cars" groups) within CAR_RANGE of the player.
func _parked_cars() -> Array:
	var out := []
	var p: Variant = PlayerManager.player
	var level := get_tree().current_scene
	if not is_instance_valid(p) or level == null:
		return out
	for cars in level.find_children("Cars", "", true, false):
		for deck in cars.get_children():
			for car in deck.get_children():
				if car is Node3D and car.is_visible_in_tree():
					var d: float = car.global_position.distance_to(p.global_position)
					if d >= CAR_RANGE.x and d <= CAR_RANGE.y and absf(car.global_position.y - p.global_position.y) < 2.0:
						out.append(car)
	return out

## A run from beside one car to beside another: {from, to} ({} = none).
func _find_run() -> Dictionary:
	var cars := _parked_cars()
	var p: Variant = PlayerManager.player
	var cam := VanishWhenUnseen.view_camera(get_tree())
	if cam == null or cars.size() < 2:
		return {}
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	var tries := 0
	cars.shuffle()
	for a: Variant in cars:
		for b: Variant in cars:
			if a == b:
				continue
			tries += 1
			if tries > 120:
				return {}
			var ca: Vector3 = a.global_position
			var cb: Vector3 = b.global_position
			var apart := Vector2(ca.x - cb.x, ca.z - cb.z).length()
			if apart < APART.x or apart > APART.y:
				continue
			var floor_a := _floor(space, ca, ex)
			var floor_b := _floor(space, cb, ex)
			if floor_a == INF or floor_b == INF or absf(floor_a - floor_b) > 0.3:
				continue
			var ya := floor_a + RADIUS
			var from_c := Vector3(ca.x, ya, ca.z)
			var to_c := Vector3(cb.x, ya, cb.z)
			# out of car A's side, across, into car B's: nothing else between
			var hb := _ray(space, from_c, to_c, ex)
			var ha := _ray(space, to_c, from_c, ex)
			if hb.is_empty() or ha.is_empty() or not b.is_ancestor_of(hb.collider) or not a.is_ancestor_of(ha.collider):
				continue
			var dir := (to_c - from_c).normalized()
			var start: Vector3 = (ha.position as Vector3) + dir * (RADIUS + 0.5)
			var end: Vector3 = (hb.position as Vector3) - dir * (RADIUS + 0.6)
			if start.distance_to(end) < 5.0:
				continue
			# the middle of the run in the player's view
			if not VanishWhenUnseen.can_see(get_tree(), (start + end) * 0.5, 40.0, 0.1):
				continue
			return {"from": start, "to": end}
	return {}

func _floor(space: PhysicsDirectSpaceState3D, at: Vector3, ex: Array[RID]) -> float:
	var h := _ray(space, at + Vector3.UP * 0.5, at + Vector3.DOWN * 3.0, ex)
	return h.position.y if h else INF

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 0xFFFFFFFF, ex)
	q.collide_with_areas = false
	return space.intersect_ray(q)

func _fire() -> void:
	var run := _run if not _run.is_empty() else _find_run()
	_run = {}
	if run.is_empty() or get_tree().current_scene == null:
		return
	var from: Vector3 = run.from
	var to: Vector3 = run.to
	var dir := (to - from).normalized()
	var tire := make_tire()
	get_tree().current_scene.add_child(tire)
	# its axle across the way it rolls (the mesh's axle is X)
	var axle := dir.cross(Vector3.UP).normalized()
	var base := Basis(axle, Vector3.UP, axle.cross(Vector3.UP).normalized())
	tire.global_position = from
	tire.global_basis = base
	var wheel: Node3D = tire.get_child(0)
	GameLog.event("EVENT", "rolling tire %.0f m" % from.distance_to(to))
	# roll: speeds up a little out of the car's shadow, slows into the other
	var length := from.distance_to(to)
	var travelled := 0.0
	var speed := SPEED * 0.6
	while travelled < length and is_instance_valid(tire) and tire.is_inside_tree():
		var dt := get_process_delta_time()
		var left := length - travelled
		speed = lerpf(speed, SPEED * clampf(left / 4.0, 0.25, 1.0), dt * 2.0)
		var step := speed * dt
		travelled += step
		tire.global_position = from + dir * travelled + Vector3.UP * (sin(travelled * 3.1) * 0.015)
		wheel.rotate_object_local(Vector3.RIGHT, -step / RADIUS)
		await get_tree().process_frame
	if not is_instance_valid(tire) or not tire.is_inside_tree():
		return
	# wobble and fall over
	var fall_side := 1.0 if randf() < 0.5 else -1.0
	var tw := tire.create_tween()
	tw.tween_property(tire, "rotation_degrees:z", tire.rotation_degrees.z + 8.0 * fall_side, 0.25)
	tw.tween_property(tire, "rotation_degrees:z", tire.rotation_degrees.z - 6.0 * fall_side, 0.25)
	tw.tween_property(tire, "rotation_degrees:z", tire.rotation_degrees.z + 90.0 * fall_side, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(tire, "global_position:y", from.y - RADIUS + 0.2, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_instance_valid(tire):
		EventSounds.play_at(get_tree(), THUD, tire.global_position, -6.0, 30.0, 0.8)
		var watch := VanishWhenUnseen.new()
		watch.points = [Vector3.ZERO, Vector3.UP * 0.3]
		watch.give_up = 45.0
		tire.add_child(watch)

## The tire (no body): a holder, with the spinning wheel under it.
static func make_tire() -> Node3D:
	var root := Node3D.new()
	root.name = "RollingTire"
	var wheel := MeshInstance3D.new()
	wheel.mesh = TIRE_MESH
	wheel.material_override = TIRE_MAT
	var box: AABB = TIRE_MESH.get_aabb()
	var r := maxf(box.size.y, box.size.z) * 0.5
	wheel.scale = Vector3.ONE * (RADIUS / maxf(r, 0.001))
	# centre the mesh on the axle
	wheel.position = -(box.get_center()) * wheel.scale.x
	var spin := Node3D.new()
	spin.name = "Spin"
	root.add_child(spin)
	spin.add_child(wheel)
	return root
