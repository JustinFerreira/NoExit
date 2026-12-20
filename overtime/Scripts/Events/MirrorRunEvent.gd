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
## - Ends once the player has seen it in the glass for SEEN_ENOUGH seconds
##   (and it has gone on MIN_TIME) - but only when they look away from the
##   glass, never while they stare at it: a breath at their ear, the double
##   is gone and the glass fades. Until then it goes on, car after car.
## - The panes: up to PANES windows (side windows, windscreens and rear
##   windows, EventDecals.side_window / end_window - raked windscreens too,
##   reflected upright) that face the player and that they have a line to; refreshed every PANE_EVERY s, faded in, only taken
##   off while off screen. Each covers that model's glass (GLASS), pillars
##   left clear.
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const Mirror = preload("res://Scripts/Office/Mirror.gd")
const MirrorBody = preload("res://Scripts/Player/MirrorBody.gd")
const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const EventDecals = preload("res://Scripts/Events/EventDecals.gd")
const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const STEPS := [
	preload("res://Assets/Audio/SFX/Footsteps/SoftStep1.wav"),
	preload("res://Assets/Audio/SFX/Footsteps/SoftStep2.wav"),
	preload("res://Assets/Audio/SFX/Footsteps/SoftStep3.wav"),
]

## Seconds seen in the glass before the end.
const SEEN_ENOUGH := 6.0
## It goes on at least this long (s), however soon it's noticed.
const MIN_TIME := 20.0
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
const PANES := 10
const CAR_RANGE := Vector2(0.5, 22.0)
const PANE_EVERY := 0.4
## Glass leaning back more than this (normal's y) isn't used - that's the
## roof or bonnet, not a window (windscreens lean to ~0.85-0.96 and are
## reflected upright, Mirror.upright).
const MAX_TILT := 0.97
## How much a windscreen must face out along the car (EventDecals.end_window).
const END_MIN_OUT := 0.05
## How much a window must face the player (its upright facing).
const MIN_FACING := 0.15
## Each model's glass (shares of its length / width / height, measured off
## the models): side = from-to along (+ = front), from-to up, pillars
## (from-to along pairs); front / back = width, from-to up, pillars
## (from-to across).
const GLASS := {
	"M_NPCar_Unwrapped": {"side": [-0.18, 0.075, 0.57, 0.915, [-0.045, -0.028]],
		"front": [0.6, 0.625, 0.91, []], "back": [0.54, 0.71, 0.87, []]},
	"M_SUV_Unwrapped": {"side": [-0.415, 0.13, 0.57, 0.915, [-0.24, -0.196, -0.041, -0.016]],
		"front": [0.6, 0.63, 0.89, []], "back": [0.5, 0.61, 0.91, []]},
	"M_Truck_Unwrapped": {"side": [0.0, 0.145, 0.625, 0.935, []],
		"front": [0.61, 0.635, 0.935, []], "back": [0.67, 0.675, 0.925, [-0.1, -0.079, 0.087, 0.101]]},
}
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
	if not is_instance_valid(p):
		return false
	return EventDecals.parked_cars(get_tree(), p.global_position, Vector2(0.0, 18.0)).size() >= 3

var _holder: Node3D
var _double: MirrorBody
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
## Bumped by each run: a run fired again (the dev map) stops the one before.
var _run_id := 0

func _fire() -> void:
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p) or get_tree().current_scene == null:
		return
	# a fresh run (the dev map can set it off again: the last run stops and
	# its panes are freed - two runs moved the one double and it stopped following)
	_run_id += 1
	var run := _run_id
	if is_instance_valid(_holder):
		_holder.queue_free()
	_track.clear()
	_panes.clear()
	_t = 0.0
	_seen = 0.0
	_mode = "follow"
	_unseen_for = 0.0
	_walked = 0.0
	_holder = Node3D.new()
	_holder.name = "MirrorRun"
	get_tree().current_scene.add_child(_holder)
	_make_double(p)
	GameLog.event("EVENT", "mirror run - something walking behind the player, only in the glass")
	var pane_timer := 0.0
	var rec_timer := 0.0
	while run == _run_id and is_instance_valid(_holder) and is_instance_valid(p) and p.is_inside_tree():
		var dt := get_process_delta_time()
		_t += dt
		if PlayerManager.dying or PlayerManager.hiding:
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
		else:
			_unseen_for += dt
		# noticed: it ends once they look away (going while they stare looks wrong)
		if _seen >= SEEN_ENOUGH and _t >= MIN_TIME and not _staring():
			GameLog.event("EVENT", "mirror run - noticed, the player looked away: it's gone")
			AudioManager.play_sound(AudioManager.HeavyBreath)
			break
		await get_tree().process_frame
	if run == _run_id:
		await _finish()

## ---------------------------------------------------------------------
## The double
## ---------------------------------------------------------------------

## A copy of the player's reflection (MirrorBody), on the mirrors-only layer.
func _make_double(p: Node3D) -> void:
	_double = MirrorBody.new()
	_double.name = "Double"
	var mat := _double.material.duplicate() as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = GLOW
	mat.emission_energy_multiplier = GLOW_ENERGY
	_double.material = mat
	_holder.add_child(_double)
	_double.build(p, Mirror.REFLECT_BIT)
	# hidden until they've walked a route it can follow (placed right away,
	# it stood on top of them) - see _move
	_double.visible = false
	_place(p.global_position, _flat(-p.CAMERA.global_basis.z))
	_track = [{"t": _t, "pos": p.global_position}]

## The double standing at `at` (feet), facing `dir`.
func _place(at: Vector3, dir: Vector3) -> void:
	_double.global_transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), at)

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

## How far the player has walked along the recorded route (units).
func _route_length(p: Node3D) -> float:
	var total := _flat_dist(p.global_position, _track[-1].pos) if not _track.is_empty() else 0.0
	for i in _track.size() - 1:
		total += _flat_dist(_track[i].pos, _track[i + 1].pos)
	return total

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
	if not _double.visible:
		if _route_length(p) < GAP.x:
			return
		var start := _route_target(p)
		_place(start, _flat(p.global_position - start))
		_double.visible = true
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
	if not is_instance_valid(_double) or not _double.visible:
		return false
	var head := _head()
	var mid := _double.global_position + Vector3.UP * 1.5
	for key: Variant in _panes:
		var m: Mirror = _panes[key].mirror
		if is_instance_valid(m) and (m.shows(head) or m.shows(mid)):
			return true
	return false

## Looking at the glass: the double in a window's picture, or a window
## near the middle of their view (_watch_panes).
func _staring() -> bool:
	if _shown():
		return true
	for key: Variant in _panes:
		if _panes[key].since >= 0.0:
			return true
	return false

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
				var pm: Variant = _panes[key].mirror
				if not is_instance_valid(pm) or pm.global_position.distance_to(from) > CAR_RANGE.y + 4.0:
					found[-1].score = -99.0
				continue
			win = _window(car, eye, end)
			if win.is_empty():
				continue
			var to_eye: Vector3 = eye - win.pos
			var n: Vector3 = win.normal
			var facing: float = Vector3(n.x, 0.0, n.z).normalized().dot(Vector3(to_eye.x, 0.0, to_eye.z).normalized())
			if facing < MIN_FACING or absf((win.normal as Vector3).y) > MAX_TILT or not VanishWhenUnseen.in_line_of_sight(get_tree(), win.pos + (win.normal as Vector3) * 0.3):
				continue
			found.append({"key": key, "score": facing * 2.0 - to_eye.length() / CAR_RANGE.y, "win": win, "end": end, "car": car})
	found.sort_custom(func(a: Variant, b: Variant) -> bool: return a.score > b.score)
	var keep := {}
	for f: Variant in found.slice(0, PANES):
		if f.score > -50.0:
			keep[f.key] = true
			if not _panes.has(f.key):
				_add_pane(f.key, f.win, f.car)
	for key: Variant in _panes.keys():
		var m: Mirror = _panes[key].mirror
		if not is_instance_valid(m):
			_panes.erase(key)
		elif not keep.has(key) and not m.drawing():
			m.queue_free()
			_panes.erase(key)

## The glass of `car` on its side or end facing `eye` (GLASS): {pos (its
## middle), normal, size, gaps (UV.x)}, or {} if the ray misses or the
## glass faces away.
func _window(car: Node3D, eye: Vector3, end: bool) -> Dictionary:
	var body := EventDecals.car_body(car)
	if body == null:
		return {}
	var model := body.mesh.resource_path.get_file().get_basename()
	if not GLASS.has(model):
		return {}
	var dims := EventDecals.car_dims(car)
	var tall := EventDecals.car_box(car).size.y
	var g: Array
	var win: Dictionary
	if end:
		win = EventDecals.end_window(car, eye, 0.5, END_MIN_OUT)   # (which end first, for the table)
		if win.is_empty():
			return {}
		var mid := EventDecals.car_box(car).get_center()
		var front_end := ((win.pos as Vector3) - mid).dot(EventDecals.car_front(car)) > 0.0
		g = GLASS[model]["front" if front_end else "back"]
		win = EventDecals.end_window(car, eye, (float(g[1]) + float(g[2])) * 0.5, END_MIN_OUT)
	else:
		g = GLASS[model].side
		var along := (float(g[0]) + float(g[1])) * 0.5
		win = EventDecals.side_window(car, eye, along - float(EventDecals.MODEL_WINDOW.get(model, 0.06)), (float(g[2]) + float(g[3])) * 0.5)
	if win.is_empty():
		return {}
	var n: Vector3 = win.normal
	var up := (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	var x_axis := up.cross(n)
	# its height up the slope of the glass, not straight up
	var lean := maxf(up.y, 0.3)
	var size: Vector2
	var cuts: Array = g[-1]
	var to_uv: Callable
	if end:
		size = Vector2(float(g[0]) * dims.y, (float(g[2]) - float(g[1])) * tall / lean)
		to_uv = func(v: float) -> float: return 0.5 + v * dims.y / size.x
	else:
		var along := (float(g[0]) + float(g[1])) * 0.5
		var sign_x := signf(x_axis.dot(EventDecals.car_front(car)))
		size = Vector2((float(g[1]) - float(g[0])) * dims.x, (float(g[3]) - float(g[2])) * tall / lean)
		to_uv = func(v: float) -> float: return 0.5 + sign_x * (v - along) * dims.x / size.x
	var gaps := Vector4(-1.0, -1.0, -1.0, -1.0)
	for i in mini(cuts.size(), 4) / 2:
		var u0: float = to_uv.call(float(cuts[i * 2]))
		var u1: float = to_uv.call(float(cuts[i * 2 + 1]))
		gaps[i * 2] = minf(u0, u1)
		gaps[i * 2 + 1] = maxf(u0, u1)
	win.size = size
	win.gaps = gaps
	return win

func _add_pane(key: String, win: Dictionary, car: Node3D) -> void:
	var n: Vector3 = win.normal
	var up := (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	var size: Vector2 = win.size
	var m := Mirror.new()
	m.name = "Pane"
	m.size = size
	m.pixels_high = 200
	m.tint = PANE_TINT
	m.corner = 0.12
	m.gaps = win.gaps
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
