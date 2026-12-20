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
## A staring angel (rogue mode): looked at for STARE_LIMIT seconds (looking
## away only slowly wears it off), it sprints at the player - seen or not -
## until it grabs them or they get SAFE_DISTANCE away.
var stare_sprint := false
const STARE_LIMIT := 9.0
const SAFE_DISTANCE := 22.0
const SPRINT_MULT := 2.5
var _stared := 0.0
var _sprinting := 0.0   # > 0 while it's mid-sprint (DevPages reads it)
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

## Someone else it saw (the running stranger - RunnerFigure calls this):
## after them before the player, by the same rules (moves only unseen); in
## reach, they're dead (prey.caught_by).
var prey: Node3D = null

func chase_prey(n: Node3D) -> bool:
	if is_instance_valid(prey):
		return prey == n
	if killing or dark_only or PlayerManager.dying:
		return false
	prey = n
	GameLog.event("ENEMY", "%s goes after %s" % [name, n.name])
	return true

func _enemy_physics(delta: float) -> void:
	# stand still unless it moves below (keeping velocity.y: gravity)
	velocity.x = 0.0
	velocity.z = 0.0
	if not _map_ready or not is_instance_valid(player) or not is_instance_valid(camera):
		return

	if prey != null and (not is_instance_valid(prey) or not prey.is_inside_tree() or killing):
		prey = null
	# Path rebuilt a few times a second, not every frame (see Enemy.set_nav_target)
	set_nav_target(prey.global_position if prey else player.global_position)
	if prey and global_position.distance_to(prey.global_position) < kill_reach * global_basis.get_scale().y + 0.5:
		if prey.has_method("caught_by"):
			prey.caught_by(self)
		prey = null
		return
	# Do nothing if the player isn't reachable via navigation
	if not nav.is_target_reachable():
		return

	if dark_only:
		_shade_physics(delta)
		return
	# a staring angel that's been looked at too long: it comes anyway, fast
	if _sprinting > 0.0:
		if global_position.distance_to(player.global_position) > SAFE_DISTANCE:
			_end_sprint()
		else:
			move_along_nav(walk_speed * SPRINT_MULT)
			return
	# Freeze while any part of the angel is on the player's screen, and for
	# a moment after
	if on_player_screen(body_grid_points() + bone_points(), screen_margin):
		_frozen_for = unfreeze_delay
		if stare_sprint:
			_stared += delta
			if _stared >= STARE_LIMIT:
				_sprinting = 1.0
		return
	_stared = maxf(_stared - delta * 0.25, 0.0)
	if _frozen_for > 0.0:
		_frozen_for -= delta
		return
	move_along_nav(walk_speed)

## A car door's grab (Enemy.rush_player) keeps the rule too: seen (or lit,
## for a shade) it stays put - the rush ran after the freeze and moved it
## anyway, the dev map still saying "frozen (seen)".
func _rush_step(delta: float) -> void:
	if _frozen_for > 0.0 and _sprinting <= 0.0:
		_rush_left = maxf(_rush_left - delta, 0.0)
		return
	super(delta)

func _end_sprint() -> void:
	_sprinting = 0.0
	_stared = 0.0

## It caught them: the sprint is over (a broken-free player isn't chased on).
func _before_kill_turn() -> void:
	_end_sprint()
