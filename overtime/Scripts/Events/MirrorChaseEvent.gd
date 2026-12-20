## No Exit
## Overtime Studios
## Mirror Chase Event (RARE - once per run, see GarageEvent)
## - The player stops to look into one of the round safety mirrors
##   (ConvexMirror) up close: in the glass, the killer is sprinting at them
##   from behind. He's only in the reflection (Mirror.REFLECT_LAYER) - turn
##   round and nobody's there; the moment they look away from the mirror
##   he's gone. Reaching them first, he's gone with a breath at their ear.
## - Its trigger is a circle in front of each dome (EventDirector): it asks
##   the director each time the player starts looking at the dome.
## - Just a model (the garage killer's skeleton and walk, sped up), no body,
##   not in the "enemy" group.
extends "res://Scripts/Events/GarageEvent.gd"

const Mirror = preload("res://Scripts/Office/Mirror.gd")
const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const KILLER_SCENE := "res://Assets/Characters/Killer/Scenes/Killer_RealSize.tscn"
## The killer's size as placed in the garage.
const KILLER_SCALE := 1.66
## "Looking at it": within this of the dome (units) and this close to the
## middle of the view (dot) - and, once he runs, still roughly at it (LOST_CONE).
const LOOK_RANGE := 9.0
const LOOK_CONE := 0.95
const LOST_CONE := 0.8
## How far behind the player he starts (tried in turn, units), how far to
## one side (so the player's own reflection doesn't hide him), how fast he
## runs (the player sprints 7.5) and the walk animation's speed-up.
const START := [8.0, 6.5, 5.0]
const SIDE := 2.2
const SPEED := 7.0
const ANIM_SPEED := 2.6
## He's gone this close to the player (units), or after this long (s).
const REACH := 1.3
const MAX_TIME := 8.0
## His faint paleness (emission, as MirrorRunEvent's double) - a plain copy
## is just black in the dark glass.
const GLOW := Color(0.55, 0.58, 0.62)
const GLOW_ENERGY := 0.45
## Set off from the dev map: seconds to wait for the player to look.
const DEV_WAIT := 4.0

## The dome's mesh (set by EventDirector).
var dome: MeshInstance3D
## The player's area while it's in the trigger.
var _near: Area3D
var _was_looking := false
var _running := false
## Where he started (dev map: INF = nowhere found).
var _spot := Vector3.INF
var _fig: Node3D

func _init() -> void:
	tier = Tier.RARE
	kind = "mirror_chase"
	min_killer_distance = 30.0

func _ready() -> void:
	var area := get_node_or_null("Area3D") as Area3D
	if area:
		area.area_exited.connect(func(a: Area3D) -> void: if a == _near: _near = null)

## Walking in only starts the watch: it asks when they look at the dome.
func _on_area_3d_area_entered(area: Area3D) -> void:
	if HelperManager.is_player_area(area):
		_near = area

func _physics_process(_delta: float) -> void:
	if _near == null or _running or (fired and not repeatable):
		_was_looking = false
		return
	var looking := looking_at_dome(LOOK_CONE)
	if looking and not _was_looking:
		super._on_area_3d_area_entered(_near)
	_was_looking = looking

func can_fire() -> bool:
	return is_instance_valid(dome) and not PlayerManager.dying and not PlayerManager.hiding

func apex() -> Vector3:
	var b := dome.mesh.get_aabb()
	return dome.global_transform * (b.get_center() + Vector3(0, b.size.y * 0.5, 0))

## The player's view is on the dome's face, close, within `cone` of the middle.
func looking_at_dome(cone: float) -> bool:
	var cam := VanishWhenUnseen.view_camera(get_tree())
	if cam == null or not is_instance_valid(dome):
		return false
	var to := apex() - cam.global_position
	var n := (dome.global_basis * Vector3.UP).normalized()
	return to.length() < LOOK_RANGE and to.dot(n) < 0.0 and (-cam.global_basis.z).dot(to.normalized()) > cone

func _fire() -> void:
	if not is_instance_valid(dome) or get_tree().current_scene == null:
		return
	_running = true
	dev_spot = apex()   # (the dev map turns the player to the mirror)
	var dev := dev_fired
	# set off from the dev map: wait for the look
	var waited := 0.0
	while dev and not looking_at_dome(LOOK_CONE) and waited < DEV_WAIT:
		waited += get_process_delta_time()
		await get_tree().process_frame
	_spot = _start_spot()
	if _spot == Vector3.INF or not looking_at_dome(LOOK_CONE):
		if dev:
			UiManager.hint("Dev: mirror chase - no room behind you here (or not looking at the mirror)", 4.0)
		_running = false
		return
	await _chase()
	_running = false

## Behind the player (away from the dome), a bit to one side, on their
## floor, with a clear line to the dome.
func _start_spot() -> Vector3:
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p):
		return Vector3.INF
	var a := apex()
	var away: Vector3 = p.global_position - a
	away.y = 0.0
	if away.length() < 0.1:
		return Vector3.INF
	away = away.normalized()
	var side := away.cross(Vector3.UP)
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	for d: float in START:
		for s: float in [SIDE, -SIDE]:
			var at: Vector3 = HelperManager.floor_at(p.get_world_3d(), p.global_position + away * d + side * s + Vector3.UP * 1.5, ex)
			if absf(at.y - p.global_position.y) > 1.0:
				continue
			var q := PhysicsRayQueryParameters3D.create(a, at + Vector3.UP * 1.6, 0xFFFFFFFF, ex)
			q.collide_with_areas = false
			if space.intersect_ray(q).is_empty():
				return at
	return Vector3.INF

func _chase() -> void:
	var p: Variant = PlayerManager.player
	_fig = make_killer()
	if _fig == null:
		return
	get_tree().current_scene.add_child(_fig)
	_fig.global_position = _spot
	# only the mirrors draw him (as they do the player's reflection)
	var cam := VanishWhenUnseen.view_camera(get_tree())
	if cam and cam.cull_mask & Mirror.REFLECT_BIT:
		cam.cull_mask &= ~Mirror.REFLECT_BIT
	AudioManager.play_sound(AudioManager.GetBassStinger(), -4.0)
	GameLog.event("EVENT", "mirror chase - the killer running at the player, only in the safety mirror")
	var t := 0.0
	while is_instance_valid(_fig) and is_instance_valid(p) and t < MAX_TIME:
		if PlayerManager.dying or not looking_at_dome(LOST_CONE):
			GameLog.event("EVENT", "mirror chase - they looked away: nobody there")
			break
		var to: Vector3 = p.global_position - _fig.global_position
		to.y = 0.0
		if to.length() < REACH:
			AudioManager.play_sound(AudioManager.HeavyBreath)
			break
		var dt := get_process_delta_time()
		_fig.global_position += to.normalized() * minf(SPEED * dt, to.length())
		_fig.global_basis = Basis.looking_at(to.normalized(), Vector3.UP, true).scaled(Vector3.ONE * KILLER_SCALE)   # (this model faces +Z)
		t += dt
		await get_tree().process_frame
	if is_instance_valid(_fig):
		_fig.queue_free()
	_fig = null

## The garage killer's model and walk, on the mirrors-only layer.
static func make_killer() -> Node3D:
	var packed: PackedScene = load(KILLER_SCENE)
	if packed == null:
		return null
	var src := packed.instantiate()
	var fig := Node3D.new()
	fig.name = "MirrorKiller"
	for part: String in ["Armature", "AnimationPlayer"]:
		var n := src.get_node_or_null(part)
		if n == null:
			src.free()
			fig.free()
			return null
		_prepare(n)
		src.remove_child(n)
		fig.add_child(n)
	src.free()
	var anim := fig.get_node("AnimationPlayer") as AnimationPlayer
	anim.speed_scale = ANIM_SPEED
	anim.autoplay = "Scene" if anim.has_animation("Scene") else anim.get_animation_list()[0]
	return fig

static func _prepare(n: Node) -> void:
	n.owner = null
	if n is VisualInstance3D:
		n.layers = Mirror.REFLECT_BIT
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (a shadow would show in the real world)
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			var mat := n.get_active_material(i) as BaseMaterial3D
			if mat:
				mat = mat.duplicate()
				mat.emission_enabled = true
				mat.emission = GLOW
				mat.emission_energy_multiplier = GLOW_ENERGY
				n.set_surface_override_material(i, mat)
	for c in n.get_children():
		_prepare(c)
