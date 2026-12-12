## No Exit
## Overtime Studios
## Camera Manager (autoload "CameraManager")
## - Holds the player's first-person camera and the car camera so other
##   scripts can switch between them.
## - Guard: while the player is free to walk (no cutscene, minigame, dialog,
##   animation, death...), the view must be the player's own camera
##   (`player.camera` - the car camera while in the car). If another camera
##   has been showing for STRAY_TIME, the player's camera is put back and
##   GameLog says which camera it was ("CAMERA"). This catches a temporary
##   camera that was never handed back - or one Godot picked by itself: when
##   the current camera leaves the tree, Godot makes some other camera in the
##   level current (often a parked car's or the cubicle's), which looked like
##   a frozen screen while the player could still walk.

extends Node

## The player's first-person camera and the car camera.

var FPCamera: Variant
var CarCamera: Variant

## How long (seconds) a stray camera may show while the player is free.
const STRAY_TIME := 0.5
var _stray := 0.0

func _process(delta: float) -> void:
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p) or not ("CAMERA" in p) or not is_instance_valid(p.CAMERA) or not player_free():
		_stray = 0.0
		return
	# out of the car, it's always their own head and camera
	var want: Camera3D = p.camera if p.Incar else p.CAMERA
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not is_instance_valid(want) or not want.is_inside_tree() or (cam == want and p.camera == want):
		_stray = 0.0
		return
	_stray += delta
	if _stray < STRAY_TIME:
		return
	_stray = 0.0
	GameLog.event("CAMERA", "view stuck on %s while the player was free - back to %s" % [cam.get_path() if cam else "<no camera>", want.get_path()])
	if not p.Incar:
		p.head = p.HEAD
		p.camera = p.CAMERA
		p.interact_ray = p.INTERACT_RAY
	want.current = true

## The player can walk and look around (the same checks Player.gd moves by).
func player_free() -> bool:
	var pm := PlayerManager
	return not (pm.InAnimation or pm.MinigameMode or pm.multiDialog or pm.dying or pm.examining
		or pm.hiding or pm.cutscene or pm.FreeRoam or pm.OpeningCutscene or GameState.is_changing_level())
