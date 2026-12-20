## No Exit
## Overtime Studios
## Office Computer
## - office_computer.tscn: an office computer with its own screen. Set `mode`
##   on the instance: Off, a screensaver, someone working (a letter or a
##   spreadsheet), Pong or Solitaire - drawn by office_screen.gdshader.
## - A lit screen glows on the desk in its colour. The light stays under
##   LevelShadows' min_energy, so it casts no shadow and isn't rescaled.
## - Only give Working / Pong / Solitaire to desks someone sits at.

extends MeshInstance3D

enum Mode { OFF, SCREENSAVER, WORKING, PONG, SOLITAIRE }

const SHADER := preload("res://Assets/Environments/Office/Computer/office_screen.gdshader")
const GLOW := {
	Mode.SCREENSAVER: Color(0.5, 0.6, 1.0),
	Mode.WORKING: Color(0.75, 0.85, 1.0),
	Mode.PONG: Color(0.8, 0.8, 0.8),
	Mode.SOLITAIRE: Color(0.45, 1.0, 0.55),
}

@export var mode: Mode = Mode.OFF

## One material per mode, shared by every screen showing it.
static var _materials: Dictionary = {}

func _ready() -> void:
	if mode == Mode.OFF:
		$Screen.queue_free()
		return
	if not _materials.has(mode):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("mode", int(mode) - 1)
		_materials[mode] = m
	$Screen/Display.material_override = _materials[mode]
	$Screen/Glow.light_color = GLOW[mode]
