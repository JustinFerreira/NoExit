## No Exit
## Overtime Studios
## Car Handprints Event (COMMON, but uncommon - low weight, long cooldown)
## - Bloody handprints slap onto the inside of a parked car's side window,
##   one after another with a thump - off the player's screen, on the side
##   facing them, so the sound turns them round. Nobody's in the car. Once
##   they've seen them and look away, they're gone (VanishWhenUnseen).
## - The prints sit right on the glass (found on the car's own mesh -
##   EventDecals.side_window / ray_mesh).
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const EventDecals = preload("res://Scripts/Events/EventDecals.gd")
const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const THUD := preload("res://Assets/Audio/SFX/thud4.wav")

## Cars this far from the player (units).
const CAR_RANGE := Vector2(5.0, 16.0)
## A print's size (units - a hand is about 0.19 m, the level 1.8x real).
const HAND := Vector2(0.3, 0.34)
const BLOOD := Color(0.5, 0.03, 0.02, 0.92)
## Seconds between slaps.
const SLAP_EVERY := Vector2(0.3, 0.6)

func _init() -> void:
	tier = Tier.COMMON
	kind = "car_handprints"
	kind_cooldown = 300.0
	weight = 0.35

## What can_fire found: {car, win} (used by _fire, a frame later).
var _pick := {}

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	_pick = _find()
	return not _pick.is_empty()

func _find() -> Dictionary:
	var p = PlayerManager.player
	if not is_instance_valid(p):
		return {}
	var cars := EventDecals.parked_cars(get_tree(), p.global_position, CAR_RANGE)
	cars.shuffle()
	for car in cars.slice(0, 12):
		var win := EventDecals.side_window(car, p.global_position, randf_range(-0.08, 0.06))
		if win.is_empty():
			continue
		var outside: Vector3 = win.pos + win.normal * 0.35
		if VanishWhenUnseen.can_see(get_tree(), outside, 60.0) or not VanishWhenUnseen.in_line_of_sight(get_tree(), outside):
			continue
		return {"car": car, "win": win}
	return {}

func _fire() -> void:
	var pick := _pick if not _pick.is_empty() else _find()
	_pick = {}
	if pick.is_empty() or get_tree().current_scene == null:
		return
	var car: Node3D = pick.car
	var win: Dictionary = pick.win
	var body := EventDecals.car_body(car)
	var n: Vector3 = win.normal
	var up := (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	var along: Vector3 = (win.front as Vector3 - n * (win.front as Vector3).dot(n)).normalized()
	var spread := Vector2(float(win.length) * 0.09, float(win.height) * 0.08)
	var holder := Node3D.new()
	holder.name = "CarHandprints"
	get_tree().current_scene.add_child(holder)
	holder.global_position = win.pos
	var mat := EventDecals.mark_material(EventDecals.hand_print(), BLOOD, true)
	var watch := VanishWhenUnseen.new()
	watch.points = [n * 0.35]
	watch.max_range = 40.0
	watch.give_up = 90.0
	watch.edge = 0.08
	watch.hold = true   # (until every print is on)
	holder.add_child(watch)
	GameLog.event("EVENT", "handprints on a car window %.0f m off" % (win.pos as Vector3).distance_to(PlayerManager.player.global_position))
	var count := randi_range(3, 5)
	for i in count:
		if not is_instance_valid(holder):
			return
		var off := Vector2(randf_range(-1.0, 1.0) * spread.x, randf_range(-0.6, 1.0) * spread.y)
		if i == count - 1:
			off.y = -spread.y * 1.3   # the last one lower, dragging down
		var want: Vector3 = (win.pos as Vector3) + along * off.x + up * off.y
		var hit := EventDecals.ray_mesh(body, want + n * 1.0, -n)
		if hit.is_empty():
			continue
		var tilt := randf_range(-0.35, 0.35)
		var mark := EventDecals.flat_mark(EventDecals.hand_print(), mat, Vector3.ZERO, hit.normal, up.rotated(hit.normal, tilt), HAND * randf_range(0.9, 1.1))
		holder.add_child(mark)
		mark.global_position = hit.pos + (hit.normal as Vector3) * 0.012
		if randf() < 0.5:
			mark.basis = mark.basis * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))   # (a left hand)
		EventSounds.play_at(get_tree(), THUD, hit.pos, -5.0, 35.0, randf_range(1.15, 1.4))
		watch.points.append(holder.to_local(hit.pos + (hit.normal as Vector3) * 0.35))
		await get_tree().create_timer(randf_range(SLAP_EVERY.x, SLAP_EVERY.y)).timeout
	if is_instance_valid(watch):
		watch.hold = false
