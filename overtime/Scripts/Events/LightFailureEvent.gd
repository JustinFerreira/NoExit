## No Exit
## Overtime Studios
## Light Failure Event
## - AREA (COMMON): a handful of the ceiling lights around the player fail at
##   once. FLOOR (RARE, once a run): every light on the player's deck does.
## - Each light either breaks outright (a pop of glass), flickers and comes
##   back, or flickers and then dies - how many of each, how long and how
##   hard it flickers and whether the dark ones come back is the strength
##   (AREA_TIERS / FLOOR_TIERS, one picked each time).
## - Dead lights are broken for good (LightBreakEvent.break_light: a power
##   box doesn't bring them back). Lights that come back skip any a power cut
##   turned off meanwhile ("broken"), so the blackout keeps its own lights.
## - EventDirector hangs these on some of the ceiling lights (setup(FLOOR)).

extends "res://Scripts/Events/GarageEvent.gd"

const EventSounds = preload("res://Scripts/Events/EventSounds.gd")
const LightBreakEvent = preload("res://Scripts/Events/LightBreakEvent.gd")
const GarageBlackout = preload("res://Scripts/Environment/GarageBlackout.gd")

enum { AREA, FLOOR }

## [chance, lights min, lights max, flicker s min, max, longest dark spell (s),
##  chance a light dies, dark s min, max (out for a while, then back; 0 = no)]
const AREA_TIERS := [
	[0.40, 3, 4, 1.5, 3.0, 0.3, 0.0, 0.0, 0.0],      # stutter - they all come back
	[0.30, 3, 5, 0.8, 2.0, 0.5, 0.6, 0.0, 0.0],      # blowout - most of them pop
	[0.22, 4, 6, 0.5, 1.5, 0.6, 0.15, 6.0, 14.0],    # dark spell - out, then back on
	[0.08, 5, 8, 2.5, 5.0, 1.0, 1.0, 0.0, 0.0],      # dead zone - every one dies
]
## Same, for the whole deck (lights min / max unused: all of them).
const FLOOR_TIERS := [
	[0.45, 0, 0, 4.0, 8.0, 1.2, 0.0, 0.0, 0.0],      # brownout - long hard flicker
	[0.35, 0, 0, 1.0, 2.5, 0.8, 0.1, 15.0, 30.0],    # outage - dark a while, then back
	[0.20, 0, 0, 3.0, 6.0, 1.6, 0.85, 0.0, 0.0],     # the deck dies - a few hang on
]
## Area lights: this far from the player at most, and on the same deck.
const AREA_RADIUS := 26.0
## Dying lights that pop straight away instead of flickering first.
const POP_CHANCE := 0.35
## Glass sounds at most (a whole deck of them at once is a wall of noise).
const MAX_GLASS := 5

var scope: int = AREA

func _init() -> void:
	tier = Tier.COMMON
	kind = "light_failure"
	kind_cooldown = 120.0
	weight = 0.8

## FLOOR: the rare whole-deck one.
func setup(s: int) -> void:
	scope = s
	if s == FLOOR:
		tier = Tier.RARE
		kind = "floor_light_failure"
		weight = 1.0

func can_fire() -> bool:
	return _pick_lights(AREA_TIERS[0] if scope == AREA else FLOOR_TIERS[0]).size() >= 2

func _fire() -> void:
	var t := _pick_tier(AREA_TIERS if scope == AREA else FLOOR_TIERS)
	var lights := _pick_lights(t)
	if lights.size() >= 2:
		await play(lights, t)

func _pick_tier(tiers: Array) -> Array:
	var r := randf()
	for t: Variant in tiers:
		r -= t[0]
		if r <= 0.0:
			return t
	return tiers[0]

## Working lights for tier t: the nearest few on the player's deck (AREA) or
## every one on it (FLOOR), nearest first. Read live from the "Lights" group.
func _pick_lights(t: Array) -> Array:
	var p: Variant = PlayerManager.player
	var at: Vector3 = p.global_position if is_instance_valid(p) else global_position
	var on_deck := _deck_lights(at)
	var out := []
	for l: Variant in on_deck:
		if is_instance_valid(l) and not l.has_meta("broken") \
				and (scope == FLOOR or l.global_position.distance_to(at) < AREA_RADIUS):
			out.append(l)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(at) < b.global_position.distance_to(at))
	if scope == AREA:
		out.resize(mini(out.size(), randi_range(t[1], t[2])))
	return out

## The lights over the deck the point `at` is on (decks as the blackout sees them).
func _deck_lights(at: Vector3) -> Array:
	var b: Variant = GarageBlackout.of(get_tree())
	var temp: Variant = null
	if b == null and get_tree().current_scene is Node3D:
		temp = GarageBlackout.new()
		temp._find_decks(get_tree().current_scene)
		b = temp
	var out: Array = b.decks[b.deck_at(at.y + 0.3)].lights.duplicate() if b else get_tree().get_nodes_in_group("Lights")
	if temp:
		temp.free()
	return out

## Plays tier t on `lights` (nearest the player first).
func play(lights: Array, t: Array) -> void:
	var tree := get_tree()
	var dying := []
	var dark := []   # out for a while, then back
	var back := []
	for l: Variant in lights:
		if randf() < t[6]:
			dying.append(l)
		elif t[8] > 0.0:
			dark.append(l)
		else:
			back.append(l)
	var glass := [MAX_GLASS]
	EventSounds.play_at(tree, AudioManager.ElectricSpark1, lights[0].global_position, -4.0, 40.0)
	# some of the dying ones just pop
	var flickering := back + dark
	for l: Variant in dying:
		if randf() < POP_CHANCE:
			_break(tree, l, glass)
		else:
			flickering.append(l)
	await _flicker(tree, flickering, randf_range(t[3], t[4]), t[5])
	if not is_inside_tree():
		return
	for l: Variant in dying:
		if is_instance_valid(l) and not l.has_meta("broken"):
			tree.create_timer(randf_range(0.0, 0.5)).timeout.connect(_break.bind(tree, l, glass))
	for l: Variant in dark:
		_set_lit(l, false)
	for l: Variant in back:
		_set_lit(l, true)
	if dark.is_empty():
		return
	await tree.create_timer(randf_range(t[7], t[8])).timeout
	if not is_inside_tree():
		return
	# they stutter back on
	EventSounds.play_at(tree, AudioManager.GetSpark(), dark[0].global_position, -8.0, 35.0)
	await _flicker(tree, dark, randf_range(0.5, 1.2), 0.3)
	for l: Variant in dark:
		_set_lit(l, true)

## The lights stutter together (a few out of step), as in lights_flash_event.
func _flicker(tree: SceneTree, lights: Array, length: float, longest_dark: float) -> void:
	if lights.is_empty():
		return
	var end := Time.get_ticks_msec() + int(length * 1000.0)
	var on := true
	while Time.get_ticks_msec() < end:
		on = not on
		for l: Variant in lights:
			_set_lit(l, on if randf() < 0.82 else not on)
		var wait := randf_range(0.04, 0.16) if on else (randf_range(0.06, 0.22) if randf() < 0.7 else randf_range(0.25, maxf(longest_dark, 0.25)))
		if randf() < 0.25:
			EventSounds.play_at(tree, AudioManager.GetSpark(), lights.pick_random().global_position, -12.0, 35.0)
		await tree.create_timer(wait).timeout
		if not is_inside_tree():
			return

## Lights a power cut (or a break) took are left alone.
func _set_lit(l: Variant, on: bool) -> void:
	if is_instance_valid(l) and not l.has_meta("broken"):
		HelperManager.set_light_panel_lit(l, on)

func _break(tree: SceneTree, l: Variant, glass: Array) -> void:
	if not is_instance_valid(l) or l.has_meta("broken"):
		return
	LightBreakEvent.break_light(tree, l, glass[0] > 0)
	glass[0] -= 1
