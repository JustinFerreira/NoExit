## No Exit
## Overtime Studios
## Minigame Light
## - The light for whichever minigame is being played (PlayerManager.MinigameMode):
##   it sits beside that minigame's camera, set up for each one in GAMES.
## - Only on while it's dark there: it checks the garage's ceiling lights all
##   the time, so it fades in if they fail halfway through, and out again if
##   the power comes back. The player's flashlight doesn't count (it points
##   wherever they were looking, not where the minigame is).
## - It isn't in the "Lights" group, so the shade doesn't count it as light.
## - Web and phone (Compatibility) draw only the first 8 lights on an object, so
##   the ceiling lights aren't drawn while this one is on (they still count as
##   on for everything else), or it could be the one left out.
## - Made once by PlayerManager; however a minigame ends, the light goes off.

extends OmniLight3D

const BLACKOUT := preload("res://Scripts/Environment/GarageBlackout.gd")

## For each minigame: how far from its camera the work is, and how bright the
## light is when it's fully dark.
const GAMES := {
	"hotwire": {"dist": 0.9, "energy": 5.0},
	"gas": {"dist": 2.0, "energy": 5.0},
	"battery": {"dist": 1.0, "energy": 3.0},
	"tire": {"dist": 1.4, "energy": 5.0},
}
## Ceiling light reaching the work, at which the light stays off.
const BRIGHT_ENOUGH := 0.5
## The same on web and phone, where the ceiling lights look much dimmer.
const BRIGHT_ENOUGH_COMPAT := 3.8
const FADE_TIME := 0.3

var _compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
var _ceiling_hidden := false

func _ready() -> void:
	light_color = Color(1.0, 0.9, 0.75)
	omni_attenuation = 0.5
	light_specular = 0.2
	light_energy = 0.0
	visible = false

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var p: Variant = PlayerManager.player
	if not PlayerManager.MinigameMode or PlayerManager.dying or cam == null or not is_instance_valid(p) or cam == p.CAMERA:
		visible = false
		light_energy = 0.0
		_hide_ceiling(false)
		return
	var g: Dictionary = GAMES[_game()]
	global_position = cam.global_transform * Vector3(-0.25, 0.3, 0.0)
	omni_range = g.dist * 4.0
	var want: float = g.energy if is_dark(cam) else 0.0
	light_energy = move_toward(light_energy, want, g.energy * delta / FADE_TIME)
	visible = light_energy > 0.0
	_hide_ceiling(visible)

func _hide_ceiling(on: bool) -> void:
	if not _compat or not (on or _ceiling_hidden):
		return
	_ceiling_hidden = on
	for l in get_tree().get_nodes_in_group("Lights"):
		var omni := l.get_node_or_null("OmniLight3D") as OmniLight3D
		if omni:
			RenderingServer.instance_set_visible(omni.get_instance(), not on and omni.is_visible_in_tree())

func _game() -> String:
	if PlayerManager.minigameOne:
		return "hotwire"
	if PlayerManager.minigameTwo:
		return "gas"
	return "battery" if PlayerManager.minigameThree else "tire"

func is_dark(cam: Camera3D) -> bool:
	# under the hood and under the dash no ceiling light gets in
	if PlayerManager.minigameThree or (PlayerManager.minigameOne and PlayerManager.player.Incar):
		return true
	return brightness_at(cam.global_transform * Vector3(0, 0, -GAMES[_game()].dist)) < (BRIGHT_ENOUGH_COMPAT if _compat else BRIGHT_ENOUGH)

## How much ceiling light reaches `point`.
func brightness_at(point: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [PlayerManager.player.get_rid()]
	var sum := 0.0
	for l in get_tree().get_nodes_in_group("Lights"):
		var omni := l.get_node_or_null("OmniLight3D") as OmniLight3D
		if omni == null or not omni.is_visible_in_tree():
			continue
		var d := omni.global_position.distance_to(point)
		var reach := omni.omni_range * omni.global_basis.get_scale().x   # (the lamps are scaled up)
		if d < reach and BLACKOUT._clear(space, omni.global_position, point, ex):
			# (how Godot fades a light with distance)
			sum += omni.light_energy * pow(1.0 - pow(d / reach, 4.0), 2.0) * pow(maxf(d, 0.1), -omni.omni_attenuation)
	return sum
