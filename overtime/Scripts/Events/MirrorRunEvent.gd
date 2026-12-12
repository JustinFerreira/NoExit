## No Exit
## Overtime Studios
## Mirror Run Event (LEGENDARY - once per playthrough, see GarageEvent)
## - For a while the parked cars' windows near the player become real
##   reflecting glass (Mirror.gd panes laid on the glass), and something
##   that looks exactly like the player walks their route a few seconds
##   behind them. It's only in the reflections (Mirror.REFLECT_LAYER) -
##   turn round and nobody's there. Its soft steps are real, though.
## - Following: the double goes where the player was DELAY seconds ago,
##   never closer than GAP.x along the way they came, facing the way it
##   walks.
## - Behind you: a window beside your path reflects what's ahead, not
##   behind - so when the player turns to a window, the double (if no window
##   is showing it right then) steps into what that window reflects, a few
##   units from the player (on the reflected line through the glass -
##   BEHIND), and stands there facing them until no window has shown it for
##   a moment; then it goes back to following.
## - It's faintly pale (GLOW) - the garage is so dark that a plain copy of
##   the player is just black in dark glass.
## - Ends once the player has seen it in the glass for SEEN_ENOUGH seconds:
##   it comes right up behind them, a breath at their ear, and the glass
##   goes dark. Or quietly, unseen, after RUN_TIME.
## - The panes: up to PANES windows (side windows and windscreens,
##   EventDecals.side_window / end_window) that face the player and that
##   they have a line to; refreshed every PANE_EVERY s, faded in, only taken
##   off while off screen.
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const Mirror = preload("res://Scripts/Office/Mirror.gd")
const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const EventDecals = preload("res://Scripts/Events/EventDecals.gd")
const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const STEPS := [
	preload("res://Assets/Audio/SFX/Footsteps/SoftStep1.wav"),
	preload("res://Assets/Audio/SFX/Footsteps/SoftStep2.wav"),
	preload("res://Assets/Audio/SFX/Footsteps/SoftStep3.wav"),
]

## Longest it goes on (seconds).
const RUN_TIME := 50.0
## Seconds seen in the glass before the end.
const SEEN_ENOUGH := 4.0
## How far behind on the route (seconds), and the closest / furthest it
## keeps along the way the player came (units).
const DELAY := 2.5
const GAP := Vector2(2.4, 8.0)
## How fast it walks (units/s) - more than the player, so it keeps up.
const SPEED := 7.5
## Stepping into a window: how much further than the glass it stands, along
## the reflected line (units), and how close to / far from the player.
const BEHIND := [2.5, 4.0, 1.5, 5.5]
const NEAR_PLAYER := Vector2(1.8, 7.0)
## Its faint paleness (emission).
const GLOW := Color(0.55, 0.58, 0.62)
const GLOW_ENERGY := 0.45
## Windows made into glass at once, cars this far off, refreshed this often.
const PANES := 4
const CAR_RANGE := Vector2(2.0, 14.0)
const PANE_EVERY := 0.4
## Glass leaning back more than this (normal's y) isn't used - it only
## reflects the dark ceiling.
const MAX_TILT := 0.5
## Dark car glass.
const PANE_TINT := Color(0.62, 0.67, 0.72)
## Seconds after the player looks at a window (it comes within LOOK_CONE of
## the middle of their view) that the double may step into it.
const FRESH := 0.35
const LOOK_CONE := 0.94
## A step sound every this many units it walks.
const STEP_EVERY := 1.7

func _init() -> void:
	tier = Tier.LEGENDARY
	kind = "mirror_run"
	min_killer_distance = 30.0

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p) or p.get_node_or_null("body") == null:
		return false
	return EventDecals.parked_cars(get_tree(), p.global_position, Vector2(0.0, 18.0)).size() >= 3

var _holder: Node3D
var _double: MeshInstance3D
## The model's resting tilt (the player's body without its turn).
var _rest := Basis()
## [{t, pos}] - where the player has been (newest last).
var _track := []
## pane key -> {mirror, since (time the player looked at it, -1 = not), car}
var _panes := {}
var _t := 0.0
var _seen := 0.0
## "follow" or "behind"
var _mode := "follow"
var _unseen_for := 0.0
var _walked := 0.0

func _fire() -> void:
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p) or get_tree().current_scene == null:
		return
	_holder = Node3D.new()
	_holder.name = "MirrorRun"
	get_tree().current_scene.add_child(_holder)
	_make_double(p)
	GameLog.event("EVENT", "mirror run - something walking behind the player, only in the glass")
	var pane_timer := 0.0
	var rec_timer := 0.0
	while is_instance_valid(_holder) and is_instance_valid(p) and p.is_inside_tree():
		var dt := get_process_delta_time()
		_t += dt
		if _t > RUN_TIME or PlayerManager.dying or PlayerManager.hiding:
			break
		rec_timer -= dt
		if rec_timer <= 0.0:
			rec_timer = 0.05
			_record(p)
		pane_timer -= dt
		if pane_timer <= 0.0:
			pane_timer = PANE_EVERY
			_update_panes(p)
		_watch_panes(p)
		_move(p, dt)
		if _shown():
			_seen += dt
			_unseen_for = 0.0
			if _seen >= SEEN_ENOUGH:
				await _close_in(p)
				break
		else:
			_unseen_for += dt
		await get_tree().process_frame
	await _finish()

## ---------------------------------------------------------------------
## The double
## ---------------------------------------------------------------------

## A copy of the player's body model, on the mirrors-only layer.
func _make_double(p: Node3D) -> void:
	var body := p.get_node("body") as MeshInstance3D
	_double = MeshInstance3D.new()
	_double.name = "Double"
	_double.mesh = body.mesh
	var mat := (body.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D if body.material_override is StandardMaterial3D else StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = GLOW
	mat.emission_energy_multiplier = GLOW_ENERGY
	_double.material_override = mat
	_double.layers = Mirror.REFLECT_BIT
	_double.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holder.add_child(_double)
	_rest = Basis.from_euler(Vector3(body.rotation.x, 0.0, body.rotation.z)).scaled(body.scale)
	# starts a little behind them, facing the way they look
	var f := _flat(-p.CAMERA.global_basis.z)
	_place(p.global_position - f * GAP.x, f)
	_track = [{"t": _t, "pos": p.global_position}]

## The double standing at `at` (feet), facing `dir`.
func _place(at: Vector3, dir: Vector3) -> void:
	_double.global_transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)) * _rest, at)

func _head() -> Vector3:
	return _double.global_position + Vector3.UP * 2.8

func _record(p: Node3D) -> void:
	var at: Vector3 = p.global_position
	var last: Vector3 = _track[-1].pos
	if at.distance_to(last) > 8.0:
		_track = []   # (moved by something else - start again)
	if _track.is_empty() or at.distance_to(last) > 0.05:
		_track.append({"t": _t, "pos": at})
	while _track.size() > 2 and _t - _track[0].t > 15.0:
		_track.pop_front()

## Where it's heading on the route: DELAY seconds back, at least GAP.x
## along the way back from the player (at most GAP.y).
func _route_target(p: Node3D) -> Vector3:
	if _track.is_empty():
		return _double.global_position
	var along := _flat_dist(p.global_position, _track[-1].pos)
	var target: Vector3 = _track[0].pos
	for i in range(_track.size() - 1, -1, -1):
		if i < _track.size() - 1:
			along += _flat_dist(_track[i].pos, _track[i + 1].pos)
		if along >= GAP.y:
			return _track[i].pos
		if _t - float(_track[i].t) >= DELAY and along >= GAP.x:
			return _track[i].pos
		target = _track[i].pos
	return target

func _move(p: Node3D, dt: float) -> void:
	if _mode == "behind":
		if _unseen_for > 1.5:
			_mode = "follow"
		else:
			# stands there, facing them
			_place(_double.global_position, _flat(p.global_position - _double.global_position))
			return
	# step in behind them in a window they've just turned to
	if not _shown():
		for key: Variant in _panes:
			var pane: Dictionary = _panes[key]
			if pane.since >= 0.0 and _t - float(pane.since) < FRESH and _behind_in(p, pane.mirror):
				_mode = "behind"
				_unseen_for = 0.0
				GameLog.event("EVENT", "mirror run - the double stands behind the player in a window")
				return
	var target := _route_target(p)
	var at := _double.global_position
	var to := Vector3(target.x - at.x, 0.0, target.z - at.z)
	var dist := to.length()
	if dist > 10.0 and not _shown():
		_place(target, _flat(p.global_position - target))   # (fell behind - catch up unseen)
		return
	if dist < 0.05:
		return
	var step := minf(dist, SPEED * dt)
	var next := at + to / dist * step
	next.y = lerpf(at.y, target.y, clampf(step / dist, 0.0, 1.0))
	_place(next, to)
	_walked += step
	if _walked >= STEP_EVERY:
		_walked = 0.0
		EventSounds.play_at(get_tree(), STEPS.pick_random(), next, -13.0, 22.0, randf_range(0.92, 1.05))

## Puts the double where `m` reflects, near the player: on the line from
## the eye to the glass, bounced off it, a little further out than the
## glass is from the eye - with nothing between it and the glass. True if
## it found a spot.
func _behind_in(p: Node3D, m: Mirror) -> bool:
	var eye: Vector3 = p.CAMERA.global_position
	var n := m.plane_normal()
	var across := m.global_basis.x.normalized() * m.size.x
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for off: Variant in [0.0, 0.25, -0.25]:
		var aim: Vector3 = m.global_position + across * off
		var d := (aim - eye).normalized()
		var r := d - n * (2.0 * d.dot(n))
		for extra: Variant in BEHIND:
			var seen_at: Vector3 = aim + r * (eye.distance_to(aim) + float(extra))
			var at := Vector3(seen_at.x, p.global_position.y, seen_at.z)
			var dp := _flat_dist(at, p.global_position)
			if dp < NEAR_PLAYER.x or dp > NEAR_PLAYER.y:
				continue
			var floor_at: Vector3 = HelperManager.floor_at(p.get_world_3d(), at + Vector3.UP * 0.5, [p.get_rid()])
			if absf(floor_at.y - p.global_position.y) > 0.8:
				continue
			var mid := floor_at + Vector3.UP * 1.6
			if not (m.shows(mid) or m.shows(floor_at + Vector3.UP * 2.8)):
				continue
			var q := PhysicsRayQueryParameters3D.create(aim + n * 0.1, mid, 0xFFFFFFFF, [p.get_rid()])
			if not space.intersect_ray(q).is_empty():
				continue   # (a car or a pillar in the way)
			_place(floor_at, _flat(p.global_position - floor_at))
			return true
	return false

## In some window's picture right now.
func _shown() -> bool:
	if not is_instance_valid(_double):
		return false
	var head := _head()
	var mid := _double.global_position + Vector3.UP * 1.5
	for key: Variant in _panes:
		var m: Mirror = _panes[key].mirror
		if is_instance_valid(m) and (m.shows(head) or m.shows(mid)):
			return true
	return false

## The end: it walks right up behind them in the glass, a breath, dark.
func _close_in(p: Node3D) -> void:
	GameLog.event("EVENT", "mirror run - it comes right up behind the player")
	var from := _double.global_position
	var away := _flat(from - p.global_position)
	var tw := _holder.create_tween()
	tw.tween_method(_close_step.bind(p, from, away), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	AudioManager.play_sound(AudioManager.HeavyBreath)
	await get_tree().create_timer(0.9).timeout
	for key: Variant in _panes:
		var m: Mirror = _panes[key].mirror
		if is_instance_valid(m):
			m.opacity = 0.0
	if is_instance_valid(_double):
		_double.queue_free()

func _close_step(k: float, p: Node3D, from: Vector3, away: Vector3) -> void:
	if is_instance_valid(p) and is_instance_valid(_double):
		_place(from.lerp(p.global_position + away * 1.1, k), _flat(p.global_position - _double.global_position))

## Takes the glass off (fading where it's in view) and tidies up.
func _finish() -> void:
	if is_instance_valid(_double):
		_double.queue_free()
	if not is_instance_valid(_holder):
		return
	var tw := _holder.create_tween().set_parallel()
	var any := false
	for key: Variant in _panes:
		var m: Mirror = _panes[key].mirror
		if is_instance_valid(m) and m.opacity > 0.0:
			tw.tween_property(m, "opacity", 0.0, 1.5)
			any = true
	if any:
		await tw.finished
	else:
		tw.kill()
	if is_instance_valid(_holder):
		_holder.queue_free()

## ---------------------------------------------------------------------
## The glass
## ---------------------------------------------------------------------

## The best windows near the player become glass; ones no longer wanted
## come off while they're off screen.
func _update_panes(p: Node3D) -> void:
	var from: Vector3 = p.global_position
	var eye: Vector3 = p.CAMERA.global_position
	var found := []
	for car: Variant in EventDecals.parked_cars(get_tree(), from, CAR_RANGE):
		for end: Variant in [false, true]:
			var key := "%d%s" % [car.get_instance_id(), "e" if end else "s"]
			var win: Dictionary
			if _panes.has(key):
				found.append({"key": key, "score": 99.0})   # (keep what's there unless far)
				if (_panes[key].mirror as Node3D).global_position.distance_to(from) > CAR_RANGE.y + 4.0:
					found[-1].score = -99.0
				continue
			win = EventDecals.end_window(car, eye) if end else EventDecals.side_window(car, eye)
			if win.is_empty():
				continue
			var to_eye: Vector3 = eye - win.pos
			var facing: float = (win.normal as Vector3).dot(to_eye.normalized())
			if facing < 0.25 or absf((win.normal as Vector3).y) > MAX_TILT or not VanishWhenUnseen.in_line_of_sight(get_tree(), win.pos + (win.normal as Vector3) * 0.3):
				continue
			found.append({"key": key, "score": facing * 2.0 - to_eye.length() / CAR_RANGE.y, "win": win, "end": end, "car": car})
	found.sort_custom(func(a: Variant, b: Variant) -> bool: return a.score > b.score)
	var keep := {}
	for f: Variant in found.slice(0, PANES):
		if f.score > -50.0:
			keep[f.key] = true
			if not _panes.has(f.key):
				_add_pane(f.key, f.win, f.end, f.car)
	for key: Variant in _panes.keys():
		var m: Mirror = _panes[key].mirror
		if not is_instance_valid(m):
			_panes.erase(key)
		elif not keep.has(key) and not m.drawing():
			m.queue_free()
			_panes.erase(key)

func _add_pane(key: String, win: Dictionary, end: bool, car: Node3D) -> void:
	var n: Vector3 = win.normal
	var up := (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	var size: Vector2
	if end:
		size = Vector2(float(win.width) * 0.55, float(win.height) * 0.2)
	else:
		size = Vector2(minf(float(win.length) * 0.26, 2.4), float(win.height) * 0.2)
	var m := Mirror.new()
	m.name = "Pane"
	m.size = size
	m.pixels_high = 200
	m.tint = PANE_TINT
	m.corner = 0.3
	m.upright = true
	m.opacity = 0.0
	_holder.add_child(m)
	m.global_transform = Transform3D(Basis(up.cross(n), up, n), (win.pos as Vector3) + n * 0.02)
	_holder.create_tween().tween_property(m, "opacity", 1.0, 1.2)
	_panes[key] = {"mirror": m, "since": -1.0, "car": car}

## When the player looked at each pane (for the double stepping into it).
func _watch_panes(p: Node3D) -> void:
	var cam: Camera3D = p.CAMERA
	var look := -cam.global_basis.z
	for key: Variant in _panes:
		var pane: Dictionary = _panes[key]
		var m: Mirror = pane.mirror
		if not is_instance_valid(m):
			continue
		if m.drawing() and look.dot((m.global_position - cam.global_position).normalized()) > LOOK_CONE:
			if pane.since < 0.0:
				pane.since = _t
		else:
			pane.since = -1.0

static func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.001 else Vector3.FORWARD

static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
