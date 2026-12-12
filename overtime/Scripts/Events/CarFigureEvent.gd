## No Exit
## Overtime Studios
## Car Figure Event (COMMON, but uncommon - low weight, long cooldown)
## - A car door shuts somewhere near. A moment later a parked car's interior
##   light flickers on - and someone is sitting in it, a dark shape against
##   the lit window, facing ahead. Not moving.
## - The parked cars' windows aren't see-through, so the lit window is a
##   panel laid on the glass (EventDecals.lit_window) with a little light
##   spilling out of it.
## - Once the player has looked at it for a while (STARE), or comes within
##   TOO_CLOSE, the light flickers out and nobody's there. Looking away after
##   seeing it: gone too (VanishWhenUnseen).
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const EventDecals = preload("res://Scripts/Events/EventDecals.gd")
const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const DOOR := preload("res://Assets/Audio/SFX/CarDoor/CloseCarDoor.mp3")
const SPARK := preload("res://Assets/Audio/SFX/Electric Spark/ElectricSpark1.mp3")

## Cars this far from the player (units).
const CAR_RANGE := Vector2(7.0, 18.0)
## Seconds of looking before the light goes.
const STARE := 3.5
## Closer than this (units) and it goes.
const TOO_CLOSE := 6.0
const LIGHT_COLOR := Color(1.0, 0.75, 0.45)

func _init() -> void:
	tier = Tier.COMMON
	kind = "car_figure"
	kind_cooldown = 320.0
	weight = 0.3
	min_killer_distance = 20.0

## What can_fire found: {car, win} (used by _fire, a frame later).
var _pick := {}

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	_pick = _find()
	return not _pick.is_empty()

## A car whose side window the player has a clear line to - on screen if
## one can be found, else just off it.
func _find() -> Dictionary:
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p):
		return {}
	var cars := EventDecals.parked_cars(get_tree(), p.global_position, CAR_RANGE)
	cars.shuffle()
	var fallback := {}
	for car: Variant in cars.slice(0, 14):
		var win := EventDecals.side_window(car, p.global_position, 0.0)
		if win.is_empty():
			continue
		var outside: Vector3 = win.pos + win.normal * 0.35
		if not VanishWhenUnseen.in_line_of_sight(get_tree(), outside):
			continue
		if VanishWhenUnseen.can_see(get_tree(), outside, 60.0, 0.1):
			return {"car": car, "win": win}
		if fallback.is_empty():
			fallback = {"car": car, "win": win}
	return fallback

func _fire() -> void:
	var pick := _pick if not _pick.is_empty() else _find()
	_pick = {}
	if pick.is_empty() or get_tree().current_scene == null:
		return
	var win: Dictionary = pick.win
	var n: Vector3 = win.normal
	var front: Vector3 = win.front
	var up := (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	var holder := Node3D.new()
	holder.name = "CarFigure"
	get_tree().current_scene.add_child(holder)
	holder.global_position = win.pos
	GameLog.event("EVENT", "someone sitting in a car %.0f m off" % (win.pos as Vector3).distance_to(PlayerManager.player.global_position))
	EventSounds.play_at(get_tree(), DOOR, win.pos, -4.0, 40.0, 0.9)
	await get_tree().create_timer(randf_range(0.8, 1.4)).timeout
	if not is_instance_valid(holder):
		return
	# the lit window (its front - the shape's face - towards the car's front)
	var mat := EventDecals.mark_material(EventDecals.lit_window(), Color(1, 1, 1, 0), true)
	var size := Vector2(float(win.length) * 0.26, float(win.height) * 0.32)
	var panel := EventDecals.flat_mark(mat, Vector3.ZERO, n, up, size)
	holder.add_child(panel)
	panel.global_position = (win.pos as Vector3) + n * 0.015
	if panel.global_basis.x.dot(front) < 0.0:
		panel.basis = panel.basis * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	var light := OmniLight3D.new()
	light.light_color = LIGHT_COLOR
	light.light_energy = 0.0
	light.omni_range = 3.0
	light.shadow_enabled = false
	holder.add_child(light)
	light.global_position = (win.pos as Vector3) + n * 0.5
	var watch := VanishWhenUnseen.new()
	watch.points = [n * 0.35, n * 0.35 + up * size.y * 0.3]
	watch.max_range = 50.0
	watch.give_up = 45.0
	watch.grace = 0.5
	holder.add_child(watch)
	await _flicker(holder, mat, light, true)
	# until they've stared long enough, or come too close
	var looked := 0.0
	while is_instance_valid(holder):
		var p: Variant = PlayerManager.player
		if not is_instance_valid(p) or p.global_position.distance_to(win.pos) < TOO_CLOSE or looked >= STARE:
			break
		if VanishWhenUnseen.can_see(get_tree(), (win.pos as Vector3) + n * 0.35, 50.0):
			looked += get_process_delta_time()
		await get_tree().process_frame
	if not is_instance_valid(holder):
		return
	watch.hold = true   # (the light goes out in view)
	EventSounds.play_at(get_tree(), SPARK, win.pos, -10.0, 25.0)
	await _flicker(holder, mat, light, false)
	if is_instance_valid(holder):
		holder.queue_free()

## The light catching (on) or dying (off) with a few flickers.
func _flicker(holder: Node3D, mat: StandardMaterial3D, light: OmniLight3D, on: bool) -> void:
	var steps := [0.0, 1.0, 0.0, 0.6, 0.1, 1.0] if on else [0.4, 1.0, 0.2, 0.7, 0.0]
	for v: Variant in steps:
		if not is_instance_valid(holder):
			return
		mat.albedo_color.a = v
		light.light_energy = v * 1.4
		await get_tree().create_timer(randf_range(0.04, 0.12)).timeout
