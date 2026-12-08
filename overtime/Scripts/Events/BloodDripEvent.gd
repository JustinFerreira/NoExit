## No Exit
## Overtime Studios
## Blood Drip Event (COMMON - see GarageEvent)
## - Dripping starts somewhere off the player's screen (DISTANCE): drops
##   fall from the pipe or ceiling overhead into a puddle that spreads. It
##   looks like water - until the player has looked at it for a moment
##   (TURN_AFTER), then it darkens to blood, drops and all. Once it's red and
##   they look away it's gone (VanishWhenUnseen).
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const EventDecals = preload("res://Scripts/Events/EventDecals.gd")
const DRIPS := preload("res://Assets/Audio/SFX/drips.wav")

## How far from the player (garage units).
const DISTANCE := Vector2(6.0, 14.0)
## Seconds the player looks at it before it turns.
const TURN_AFTER := 1.2
const TURN_TIME := 2.5
## Puddle size (units) at the start and fully spread, and how long that takes.
const PUDDLE_SIZE := Vector2(0.4, 1.6)
const SPREAD_TIME := 10.0
## Seconds between drops.
const DROP_EVERY := Vector2(0.45, 0.9)
## (Unshaded - the garage is too dark to see a shaded puddle.)
const WATER := Color(0.2, 0.23, 0.26, 0.45)
const BLOOD := Color(0.5, 0.02, 0.02, 0.95)

func _init() -> void:
	tier = Tier.COMMON
	kind = "blood_drip"
	kind_cooldown = 150.0
	weight = 0.8

## The spot can_fire found: {floor, top} (used by _fire, a frame later).
var _spot := {}

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	_spot = _find_spot()
	return not _spot.is_empty()

## A floor spot off screen with something overhead to drip from.
func _find_spot() -> Dictionary:
	var p = PlayerManager.player
	if not is_instance_valid(p):
		return {}
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for i in 6:
		var at := VanishWhenUnseen.spot_out_of_view(get_tree(), DISTANCE, 50.0, 8)
		if at == Vector3.INF or not VanishWhenUnseen.in_line_of_sight(get_tree(), at + Vector3.UP * 0.1):
			continue   # (the puddle itself must be in sight - not behind a car)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.UP * 9.0, 0xFFFFFFFF, [p.get_rid()])
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.position as Vector3).y - at.y < 2.0:
			continue
		return {"floor": at, "top": (hit.position as Vector3) + Vector3.DOWN * 0.05}
	return {}

func _fire() -> void:
	var spot := _spot if not _spot.is_empty() else _find_spot()
	_spot = {}
	if spot.is_empty() or get_tree().current_scene == null:
		return
	var floor_at: Vector3 = spot.floor
	var top: Vector3 = spot.top
	var holder := Node3D.new()
	holder.name = "BloodDrip"
	get_tree().current_scene.add_child(holder)
	holder.global_position = floor_at
	# the puddle
	var mat := EventDecals.mark_material(EventDecals.puddle(), WATER, true)
	var puddle := EventDecals.flat_mark(EventDecals.puddle(), mat, Vector3.ZERO, Vector3.UP, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), Vector2.ONE)
	holder.add_child(puddle)
	puddle.scale = Vector3.ONE * PUDDLE_SIZE.x
	holder.create_tween().tween_property(puddle, "scale", Vector3.ONE * PUDDLE_SIZE.y, SPREAD_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	# the drops (sharing the puddle's material - they turn with it)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(WATER, 1.0)
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var timer := Timer.new()
	timer.one_shot = true
	holder.add_child(timer)
	timer.timeout.connect(_drop.bind(holder, timer, top, drop_mat))
	timer.start(0.2)
	# the sound
	var drips := AudioStreamPlayer3D.new()
	drips.stream = DRIPS
	drips.bus = "SFX"
	drips.volume_db = -3.0
	drips.max_distance = 30.0
	holder.add_child(drips)
	drips.position = Vector3.UP * 1.0
	drips.finished.connect(drips.play)
	drips.play()
	var watch := VanishWhenUnseen.new()
	watch.points = [Vector3.UP * 0.05, Vector3.UP * ((top.y - floor_at.y) * 0.5)]
	watch.max_range = 40.0
	watch.give_up = 70.0
	watch.grace = 0.3
	watch.hold = true   # (until it's turned)
	holder.add_child(watch)
	GameLog.event("EVENT", "dripping %.0f m off" % floor_at.distance_to(PlayerManager.player.global_position))
	# it turns once they've looked at it a moment
	var looked := 0.0
	while is_instance_valid(holder) and looked < TURN_AFTER:
		if VanishWhenUnseen.can_see(get_tree(), floor_at + Vector3.UP * 0.05, 40.0, 0.05):
			looked += get_process_delta_time()
		await get_tree().process_frame
	if not is_instance_valid(holder):
		return
	GameLog.event("EVENT", "the drip turns to blood")
	var tw := holder.create_tween().set_parallel()
	tw.tween_property(mat, "albedo_color", BLOOD, TURN_TIME)
	tw.tween_property(drop_mat, "albedo_color", Color(BLOOD, 1.0), TURN_TIME * 0.5)
	await tw.finished
	if is_instance_valid(watch):
		watch.hold = false
		watch.was_seen = false

## One drop falls from `top` to the puddle; the next is timed after it.
func _drop(holder: Node3D, timer: Timer, top: Vector3, mat: Material) -> void:
	if not is_instance_valid(holder) or not holder.is_inside_tree():
		return
	var d := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.12
	s.radial_segments = 6
	s.rings = 3
	d.mesh = s
	d.material_override = mat
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(d)
	d.global_position = top
	var fall: float = maxf(top.y - holder.global_position.y, 0.5)
	var t := sqrt(2.0 * fall / 9.8 / 1.8)   # (the level is 1.8x real size)
	var tw := d.create_tween()
	tw.tween_property(d, "position:y", 0.03, t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(d.queue_free)
	timer.start(randf_range(DROP_EVERY.x, DROP_EVERY.y))
