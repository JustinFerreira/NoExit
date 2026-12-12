## No Exit
## Overtime Studios
## Weeping Angel
## - Enemy that only moves while the player is NOT looking at it. (A staring
##   angel - stare_sprint - sprints at them if they look at it too long.)
## Automatically inactive when the player is outside its NavigationRegion3D.
## - built on Enemy (see Enemy.gd)

extends Enemy

const WALK_SPEED: float = 3.0
## Its speed (rogue rounds vary it - a really fast angel now and then).
var walk_speed: float = WALK_SPEED
## A staring angel (rogue mode): looked at for STARE_LIMIT seconds straight, it
## sprints at the player for SPRINT_TIME - seen or not.
var stare_sprint := false
const STARE_LIMIT := 3.0
const SPRINT_TIME := 2.5
const SPRINT_MULT := 2.5
var _stared := 0.0
var _sprinting := 0.0
## Freezes the moment any part of it is on the player's screen (plus this
## much past the screen edge, as a fraction of the screen).
@export var screen_margin: float = 0.08
## Stays frozen this long after it leaves the player's view, so a quick
## glance away (or flicking past it) doesn't let it lunge.
@export var unfreeze_delay: float = 0.5

var _frozen_for: float = 0.0

## A shade (rogue blackout rounds - RogueRun "shade"): it doesn't care if
## it's seen - it moves only while it's in complete darkness, and freezes in
## any light: a powered ceiling light or the player's flashlight beam
## (GarageBlackout.is_lit). Pitch black, so only light shows it.
var dark_only := false
const GarageBlackout = preload("res://Scripts/Environment/GarageBlackout.gd")
## How often (s) it checks for light, and how long it stays frozen after.
const LIGHT_CHECK := 0.1
const LIGHT_HOLD := 0.35
var _light_t := 0.0
var _in_light := false

## Makes this angel a shade (call once, after it's set up).
func make_shade() -> void:
	dark_only = true
	stare_sprint = false
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.015, 0.015, 0.02)
	black.roughness = 1.0
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = black

func _shade_physics(delta: float) -> void:
	_light_t -= delta
	if _light_t <= 0.0:
		_light_t = LIGHT_CHECK
		var me: Array[RID] = [get_rid()]
		_in_light = false
		for pt: Variant in body_points([0.15, 0.5, 0.9]):
			if GarageBlackout.is_lit(get_world_3d(), pt, me):
				_in_light = true
				break
	if _in_light:
		_frozen_for = LIGHT_HOLD
		return
	if _frozen_for > 0.0:
		_frozen_for -= delta
		return
	move_along_nav(walk_speed)

var _map_ready: bool = false

func _enemy_ready() -> void:
	# gravity on, or it can walk up a ramp but never back down one
	use_gravity = true
	model_faces_plus_z = false
	acceleration = 1.0
	# Wait for the navigation map to finish its first sync before moving. One
	# added mid-round (RogueRun._another_angel) finds it already synced, and
	# the signal may never come again: it stood still all round.
	if NavigationServer3D.map_get_iteration_id(nav.get_navigation_map()) > 0:
		_map_ready = true
		return
	NavigationServer3D.map_changed.connect(_on_nav_map_changed)

func _on_nav_map_changed(_map: RID) -> void:
	if NavigationServer3D.map_get_iteration_id(nav.get_navigation_map()) > 0:
		_map_ready = true
		NavigationServer3D.map_changed.disconnect(_on_nav_map_changed)

## The level calls this every frame; the angel always goes for the player
## itself, so this is ignored.
func target_position(_target: Vector3) -> void:
	pass

func _enemy_physics(delta: float) -> void:
	# stand still unless it moves below (keeping velocity.y: gravity)
	velocity.x = 0.0
	velocity.z = 0.0
	if not _map_ready or not is_instance_valid(player) or not is_instance_valid(camera):
		return

	# Path rebuilt a few times a second, not every frame (see Enemy.set_nav_target)
	set_nav_target(player.global_position)
	# Do nothing if the player isn't reachable via navigation
	if not nav.is_target_reachable():
		return

	if dark_only:
		_shade_physics(delta)
		return
	# a staring angel that's been looked at too long: it comes anyway, fast
	if _sprinting > 0.0:
		_sprinting -= delta
		if _sprinting <= 0.0:
			_stared = 0.0
		move_along_nav(walk_speed * SPRINT_MULT)
		return
	# Freeze while any part of the angel is on the player's screen, and for
	# a moment after
	if on_player_screen(body_grid_points() + bone_points(), screen_margin):
		_frozen_for = unfreeze_delay
		if stare_sprint:
			_stared += delta
			if _stared >= STARE_LIMIT:
				_sprinting = SPRINT_TIME
		return
	_stared = maxf(_stared - delta * 0.5, 0.0)
	if _frozen_for > 0.0:
		_frozen_for -= delta
		return
	move_along_nav(walk_speed)
