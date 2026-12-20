## No Exit
## Overtime Studios
## Convex Mirror
## - The round safety mirrors by the garage's elevators and stairs (the
##   ReflectiveSign domes) really reflect, like the bathroom mirror
##   (Mirror.gd), but bulging: a wide camera at the dome looks out the way
##   the player's view bounces off its middle, and every point of the glass
##   shows what bounces off the dome there (ConvexMirror.gdshader) - so it's
##   the fish-eye view of a real one.
## - Put one under each dome's node: ConvexMirror.attach(level). It works out
##   the dome from its mesh (a cap rising along the mesh's +Y).
## - Like Mirror.gd: only draws while the player is within RANGE and it's on
##   screen, and the player's body shows in it (Mirror.REFLECT_LAYER).

extends Node3D

const MIRROR := preload("res://Scripts/Office/Mirror.gd")
const SHADER := preload("res://Scripts/Environment/ConvexMirror.gdshader")
const RANGE := 20.0
## How wide the camera sees (degrees) - more than the dome ever bounces.
const FOV := 150.0
const PIXELS := 320

var _dome: MeshInstance3D
var _view: SubViewport
var _cam: Camera3D
var _mat: ShaderMaterial
var _seen: VisibleOnScreenNotifier3D
var _on := false
## The dome in its mesh's own units: base radius and height.
var _apex_local := Vector3.ZERO
var _centre_local := Vector3.ZERO

## Gives every ReflectiveSign dome in `level` a working mirror.
static func attach(level: Node) -> void:
	for sign in level.find_children("ReflectiveSign*", "Node3D", true, false):
		var mesh := sign.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if mesh == null or mesh.mesh == null or sign.has_node("ConvexMirror"):
			continue
		var m := Node3D.new()
		m.set_script(load("res://Scripts/Environment/ConvexMirror.gd"))
		m.name = "ConvexMirror"
		m.set("_dome", mesh)
		sign.add_child(m)

func _ready() -> void:
	var box := _dome.mesh.get_aabb()
	var a := maxf(box.size.x, box.size.z) * 0.5   # base radius
	var h := box.size.y                            # how far it bulges
	var base := box.get_center() - Vector3(0, box.size.y * 0.5, 0)
	_apex_local = base + Vector3(0, h, 0)
	# the sphere the cap is part of
	var r := (a * a + h * h) / (2.0 * h)
	_centre_local = _apex_local - Vector3(0, r, 0)
	_view = SubViewport.new()
	_view.size = Vector2i(PIXELS, PIXELS)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.positional_shadow_atlas_size = 1024
	add_child(_view)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 0.05
	_cam.far = 60.0
	_cam.cull_mask = (0xFFFFF | MIRROR.REFLECT_BIT) & ~MIRROR.GLASS_BIT & ~MIRROR.OUTLINE_BITS
	_view.add_child(_cam)
	_cam.current = true
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("reflection", _view.get_texture())
	_mat.set_shader_parameter("tan_half", tan(deg_to_rad(FOV * 0.5)))
	var old := _dome.material_override as BaseMaterial3D
	if old:
		_mat.set_shader_parameter("frame_tex", old.albedo_texture)
	_mat.set_shader_parameter("rim_y", base.y + h * 0.3)
	_dome.material_override = _mat
	_dome.layers = MIRROR.GLASS_BIT   # (its own camera doesn't see it)
	_seen = VisibleOnScreenNotifier3D.new()
	_seen.aabb = box
	_dome.add_child(_seen)

func _exit_tree() -> void:
	_set_on(false)

func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var apex := _dome.global_transform * _apex_local
	var n := (_dome.global_basis * Vector3.UP).normalized()
	var want := eye != null and eye != _cam and _seen.is_on_screen() \
		and eye.global_position.distance_to(apex) < RANGE and (eye.global_position - apex).dot(n) > 0.0
	_set_on(want)
	if not want:
		return
	if eye.cull_mask & MIRROR.REFLECT_BIT:
		eye.cull_mask &= ~MIRROR.REFLECT_BIT
	# looking the way the view bounces off the dome's middle
	var look := (apex - eye.global_position).normalized().bounce(n)
	var up := Vector3.UP if absf(look.dot(Vector3.UP)) < 0.95 else n
	_cam.global_transform = Transform3D(Basis.looking_at(look, up), apex + n * 0.01)
	_mat.set_shader_parameter("world_to_cam", _cam.global_basis.inverse())
	_mat.set_shader_parameter("centre", _dome.global_transform * _centre_local)

func _set_on(on: bool) -> void:
	if on == _on:
		return
	_on = on
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	MIRROR._drawing = maxi(MIRROR._drawing + (1 if on else -1), 0)
	MIRROR._show_body(MIRROR._drawing > 0)
