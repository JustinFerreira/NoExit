## No Exit
## Overtime Studios
## Distant Killer Event (COMMON - see GarageEvent)
## - A still figure of the killer turns up far off in the fog (DISTANCE),
##   somewhere off the player's screen but in a clear line from them, facing
##   them. Turn round and he's standing there; look away and he's gone (like
##   the disappearing killer - VanishWhenUnseen). Never seen, he goes after
##   a while anyway.
## - Just a model (no body, can't hurt anyone, not in the "enemy" group).
## - Only with the real killer well away (min_killer_distance), so there's
##   never two of him in view.
## - Put on some of the ceiling lights at load (EventDirector).

extends "res://Scripts/Events/GarageEvent.gd"

const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const KILLER_SCENE := "res://Assets/Characters/Killer/Scenes/disapearing_enemy.tscn"
## How far from the player (garage units) - out where the fog thickens.
const DISTANCE := Vector2(18.0, 28.0)
## The killer model's armature as placed in the garage (the scene's own
## offset is off).
const ARMATURE_XFORM := "Transform3D(-1, 8.74227e-08, 3.82137e-15, 0, -4.37114e-08, 1, 8.74227e-08, 1, 4.37114e-08, -0.189284, 0.0160022, -0.484916)"
const SKELETON_SCALE := 1.1342

func _init() -> void:
	tier = Tier.COMMON
	kind = "distant_killer"
	kind_cooldown = 160.0
	weight = 0.7
	min_killer_distance = 30.0

## The spot can_fire found (used by _fire, a frame later).
var _spot := Vector3.INF

func can_fire() -> bool:
	if PlayerManager.dying or PlayerManager.hiding:
		return false
	_spot = VanishWhenUnseen.spot_out_of_view(get_tree(), DISTANCE, 40.0, 16)
	return _spot != Vector3.INF

func _fire() -> void:
	var at := _spot if _spot != Vector3.INF else VanishWhenUnseen.spot_out_of_view(get_tree(), DISTANCE, 40.0, 24)
	_spot = Vector3.INF
	if at == Vector3.INF or get_tree().current_scene == null:
		return
	var fig := make_figure()
	if fig == null:
		return
	get_tree().current_scene.add_child(fig)
	fig.global_position = at
	dev_spot = at + Vector3.UP * 1.8
	var to: Vector3 = PlayerManager.player.global_position - at
	to.y = 0.0
	if to.length() > 0.01:
		fig.global_basis = Basis.looking_at(to.normalized())   # (this model faces -Z: its tie, not its back)
	var watch := VanishWhenUnseen.new()
	watch.points = [Vector3.UP * 0.6, Vector3.UP * 1.8, Vector3.UP * 3.0]
	watch.max_range = 60.0
	watch.give_up = 60.0
	fig.add_child(watch)
	GameLog.event("EVENT", "distant killer %.0f m off" % at.distance_to(PlayerManager.player.global_position))

## The killer's model, standing still (no body or script).
static func make_figure() -> Node3D:
	var packed: PackedScene = load(KILLER_SCENE)
	if packed == null:
		return null
	var src := packed.instantiate()
	var arm := src.get_node_or_null("Armature") as Node3D
	if arm == null:
		src.free()
		return null
	src.remove_child(arm)
	src.free()
	arm.transform = str_to_var(ARMATURE_XFORM)
	var sk := arm.get_node_or_null("Skeleton3D") as Node3D
	if sk:
		sk.scale = Vector3.ONE * SKELETON_SCALE
	var fig := Node3D.new()
	fig.name = "DistantKiller"
	fig.add_child(arm)
	_owner_clear(arm)
	return fig

static func _owner_clear(n: Node) -> void:
	n.owner = null
	for c in n.get_children():
		_owner_clear(c)
