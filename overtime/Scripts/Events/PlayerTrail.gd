## No Exit
## Overtime Studios
## Player Trail
## - Remembers where the player has walked lately in the garage: a point
##   every STEP units of floor they cover (the newest last), up to KEEP of
##   them. Events read it (ExtraFootprintsEvent leaves prints along it).
## - Starts over if they jump far at once (a level spawn, a teleport) or
##   change floor. (Points in a jump are fine - prints are put on the floor.)
## - EventDirector puts one in the garage at load. `PlayerTrail.current`.

extends Node

const STEP := 1.0
const KEEP := 70

static var current: Node = null

## The points (world, on the floor - feet), oldest first.
var points: PackedVector3Array = []

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func _physics_process(_delta: float) -> void:
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p) or not p.is_inside_tree():
		return
	var at: Vector3 = p.global_position
	if points.is_empty():
		points.append(at)
		return
	var last := points[points.size() - 1]
	var d := Vector2(at.x - last.x, at.z - last.z).length()
	if d > STEP * 6.0 or absf(at.y - last.y) > 1.5:
		points.clear()
		points.append(at)
		return
	if d >= STEP:
		points.append(at)
		if points.size() > KEEP:
			points.remove_at(0)

## Length of the trail (units), from point `from` to the newest.
func length_from(from: int) -> float:
	var total := 0.0
	for i in range(maxi(from, 0) + 1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total
