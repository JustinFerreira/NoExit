## No Exit
## Overtime Studios
## Mirror
## - A real reflecting mirror: a camera mirrored through the glass renders
##   the room into a texture that's shown on the glass (a planar
##   reflection). Its picture is cut to exactly the glass (an off-centre
##   frustum whose near plane is the glass), so nothing behind the mirror
##   gets in.
## - The glass is a QuadMesh `size` big in this node's X/Y, facing +Z (turn
##   the node so +Z points out into the room).
## - Only renders while the player is within RANGE and the glass is on
##   screen (VisibleOnScreenNotifier3D) - otherwise it keeps its last picture.
## - The player has no body in first person, so the first mirror to draw
##   gives them one (MirrorBody.gd: arms, idle and walking) on
##   REFLECT_LAYER, which only mirror cameras draw - you see yourself in it
##   and nowhere else. Anything else put on REFLECT_LAYER shows up only in
##   mirrors too (for "something's behind you in the mirror" events).
## - `corner` > 0 makes it a pane of glass instead of a wall mirror: rounded
##   corners and an `opacity` to fade it in and out (a shader - car windows
##   in MirrorRunEvent). `shows(point)` says whether a point is in its picture
##   right now. `upright` makes leaning glass (car windows lean back)
##   reflect as if it stood straight up - real leaning glass only shows the
##   ceiling, which in the garage is black.
## - Used by OfficeWing (the bathroom, over the sinks) and MirrorRunEvent
##   (parked cars' windows).

extends Node3D

## Render layer only mirrors draw (the player's reflection).
const REFLECT_LAYER := 17
const REFLECT_BIT := 1 << (REFLECT_LAYER - 1)
## The glass's own layer (the mirror camera skips it).
const GLASS_LAYER := 16
const GLASS_BIT := 1 << (GLASS_LAYER - 1)
## Outline layers (OutlineManager) - a mirror never draws those.
const OUTLINE_BITS := (1 << 18) | (1 << 19)
## Only draws while the player's camera is this close (units).
const RANGE := 28.0
const MirrorBody := preload("res://Scripts/Player/MirrorBody.gd")
const GLASS_SHADER := preload("res://Scripts/Office/MirrorGlass.gdshader")

## Glass size in this node's own units.
@export var size := Vector2(2.0, 1.0)
## Picture height in pixels (the width follows the glass's shape).
@export var pixels_high := 360
## The glass's colour (a wall mirror: slightly dark and cold).
@export var tint := Color(0.93, 0.96, 0.97)
## Rounded corners (share of the short side). 0 = a plain wall mirror.
@export_range(0.0, 0.5) var corner := 0.0
## Reflect as if the glass stood straight up (see above).
@export var upright := false
## Glass only: up to two strips across left clear (UV.x from-to pairs).
var gaps := Vector4(-1.0, -1.0, -1.0, -1.0)
## How much it shows (glass with corner > 0 only): 0 = not there.
var opacity := 1.0:
	set(v):
		opacity = v
		if _glass and _glass.material_override is ShaderMaterial:
			(_glass.material_override as ShaderMaterial).set_shader_parameter("opacity", v)

## How many mirrors are drawing now (the player's body shows while > 0).
static var _drawing := 0

var _view: SubViewport
var _cam: Camera3D
var _glass: MeshInstance3D
var _seen: VisibleOnScreenNotifier3D
var _on := false

func _ready() -> void:
	var aspect := size.x / size.y
	_view = SubViewport.new()
	_view.name = "Reflection"
	_view.size = Vector2i(maxi(int(round(pixels_high * aspect)), 8), pixels_high)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.positional_shadow_atlas_size = 1024
	add_child(_view)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_FRUSTUM
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.cull_mask = (0xFFFFF | REFLECT_BIT) & ~GLASS_BIT & ~OUTLINE_BITS
	_view.add_child(_cam)
	_cam.current = true
	# the glass
	var quad := QuadMesh.new()
	quad.size = size
	_glass = MeshInstance3D.new()
	_glass.name = "Glass"
	_glass.mesh = quad
	if corner > 0.0:
		var sm := ShaderMaterial.new()
		sm.shader = GLASS_SHADER
		sm.set_shader_parameter("reflection", _view.get_texture())
		sm.set_shader_parameter("tint", tint)
		sm.set_shader_parameter("size", size)
		sm.set_shader_parameter("corner", corner)
		sm.set_shader_parameter("opacity", opacity)
		sm.set_shader_parameter("gaps", gaps)
		_glass.material_override = sm
	else:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = tint
		mat.albedo_texture = _view.get_texture()
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		# (the picture is seen from behind the glass - flip it left to right)
		mat.uv1_scale = Vector3(-1.0, 1.0, 1.0)
		mat.uv1_offset = Vector3(1.0, 0.0, 0.0)
		_glass.material_override = mat
	_glass.layers = GLASS_BIT
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glass)
	_seen = VisibleOnScreenNotifier3D.new()
	_seen.aabb = AABB(Vector3(-size.x * 0.5, -size.y * 0.5, -0.01), Vector3(size.x, size.y, 0.02))
	add_child(_seen)

func _exit_tree() -> void:
	_set_on(false)

func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var want := eye != null and opacity > 0.01 and _seen.is_on_screen() and eye.global_position.distance_to(global_position) < RANGE
	if want:
		want = _place(eye)
	_set_on(want)

## Drawing right now (near, on screen, and the eye in front of it).
func drawing() -> bool:
	return _on

## Whether `point` is in the mirror's picture right now (not counting
## anything in the way).
func shows(point: Vector3) -> bool:
	return _on and _cam.is_position_in_frustum(point)

## The way the reflecting plane faces (flattened when `upright`).
func plane_normal() -> Vector3:
	var n := global_basis.z.normalized()
	if upright and absf(n.y) < 0.95:
		n = Vector3(n.x, 0.0, n.z).normalized()
	return n

## Puts the mirror camera where the eye's reflection is, its frustum cut to
## the glass. False if the eye is behind the glass.
func _place(eye: Camera3D) -> bool:
	var gb := global_basis
	var n := gb.z.normalized()
	var up := gb.y.normalized()
	var high := size.y * gb.y.length()
	if upright and absf(n.y) < 0.95:
		high *= absf(up.y)
		n = Vector3(n.x, 0.0, n.z).normalized()
		up = Vector3.UP
	var c := global_position
	var p := eye.global_position
	var d := (p - c).dot(n)
	if d < 0.05:
		return false
	var mirrored := p - n * (2.0 * d)
	# looking out through the glass (-Z = n), upright with the glass
	var z := -n
	var x := up.cross(z).normalized()
	_cam.global_transform = Transform3D(Basis(x, up, z), mirrored)
	var to_c := c - mirrored
	_cam.set_frustum(high, Vector2(to_c.dot(x), to_c.dot(up)), d, eye.far)
	_eye_mask(eye)
	return true

## The player's own camera never draws the reflection layer.
func _eye_mask(eye: Camera3D) -> void:
	if eye.cull_mask & REFLECT_BIT:
		eye.cull_mask &= ~REFLECT_BIT

func _set_on(on: bool) -> void:
	if on == _on:
		return
	_on = on
	if is_instance_valid(_view):
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_drawing = max(_drawing + (1 if on else -1), 0)
	_show_body(_drawing > 0)

## The player's reflection (built the first time; stopped while no mirror draws).
static func _show_body(shown: bool) -> void:
	var p: Variant = PlayerManager.player
	if not is_instance_valid(p):
		return
	var body := p.get_node_or_null("MirrorBody") as Node3D
	if body == null:
		if not shown:
			return
		body = MirrorBody.new()
		body.name = "MirrorBody"
		p.add_child(body)
		body.build(p, REFLECT_BIT)
	body.visible = shown
	body.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
