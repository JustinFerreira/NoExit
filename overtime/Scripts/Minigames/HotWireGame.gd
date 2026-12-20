## No Exit
## Overtime Studios
## Hot Wire Game
## - The hot-wire minigame (opened from the steering wheel): a close look at
##   the loose wires under the dash. The player's hand (WireHand) drags one
##   red wire over to the other; bare ends of two different colours touching
##   spark and spring back. Pulled too far, a wire slips out of the hand.
## - Opened at the car (site null) or, in rogue mode, at a toll booth boom arm
##   (site = the arm, set by GateHotwire): the set is built by whichever it
##   is and hides it while playing; at the arm, finishing lifts it for good.
## - Player does the taking and dragging, as in the battery minigame (the wires
##   are the "hotwire" group); this builds the set and checks what's touching.

extends Control

const COLORS := {
	"red": Color(0.75, 0.06, 0.05), "blue": Color(0.08, 0.2, 0.65),
	"yellow": Color(0.8, 0.62, 0.08), "white": Color(0.75, 0.75, 0.7),
}
## Where the loose ends lie (set space, metres: x right, z toward the player).
const SLOTS: Array[Vector3] = [
	Vector3(-0.46, 0, 0.06), Vector3(-0.23, 0, -0.06), Vector3(0, 0, 0.12),
	Vector3(0.23, 0, -0.06), Vector3(0.46, 0, 0.06),
]
const ROOT_Z := -0.55        # where they come out of the dash
const REACH := 0.95          # how long a wire is
const TIP := 0.12            # grip to bare end
const TOUCH := 0.06          # bare ends this close touch
const JOIN := 0.1            # ... and the two reds, a bit further off
const WireCord := preload("res://Scripts/Minigames/WireCord.gd")
## The boom arm being hot-wired (GateHotwire), or null for the car.
static var site: Node3D

var _rig: Node3D
var _ui: CanvasLayer
var _ends: Array[Node3D] = []
var _hidden: Node3D          # the wheel or the arm, hidden while playing: it's in the way
var _busy := false           # joined, or wires springing back

func _ready() -> void:
	process_priority = 10    # after Player has moved the wire it's holding

func _process(_delta: float) -> void:
	var on: bool = PlayerManager.minigameOne and not PlayerManager.dying
	if on and _rig == null:
		_open()
	elif not on and _rig:
		_close()
	if _rig:
		_update_wires()

func _open() -> void:
	visible = true
	_busy = false
	PlayerManager.HideDialog()   # the "hot wire my own car" line, in the way
	AnimationManager.CarInteractRay.enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_ui = CanvasLayer.new()
	_ui.layer = 45
	add_child(_ui)
	UiManager.minigame_text(_ui, "Touch the two red wires together")
	_build()

func _close() -> void:
	visible = false
	if is_instance_valid(PlayerManager.player):
		PlayerManager.player.grabbed_object = null
	_ends.clear()
	_hidden.visible = true
	_rig.queue_free()
	_rig = null
	_ui.queue_free()
	if not PlayerManager.dying:   # caught: the kill has their own eyes
		if site:
			PlayerManager.player.CAMERA.current = true
		else:
			get_parent().current = true   # back to the driver's view
	site = null

## ---------------------------------------------------------------------
## Playing
## ---------------------------------------------------------------------

func _tip(end: Node3D) -> Vector3:
	return end.position + end.basis.z * TIP

func _update_wires() -> void:
	var held: Node3D = PlayerManager.player.grabbed_object
	for end in _ends:
		var root: Vector3 = end.get_meta("root")
		if end == held and not _busy:
			var off := end.position - root
			if off.length() > REACH:
				end.position = root + off.normalized() * REACH
				PlayerManager.player.release_grabbed_object()
		_aim(end)
		_bend(end)
	if _busy:
		return
	for i in _ends.size():
		for j in range(i + 1, _ends.size()):
			var a := _ends[i]
			var b := _ends[j]
			var reds: bool = a.get_meta("color") == "red" and b.get_meta("color") == "red"
			if _tip(a).distance_to(_tip(b)) < (JOIN if reds else TOUCH):
				if reds:
					_join(a, b)
				else:
					_short(a, b)
				return

## Points a wire's end away from where it comes out of the dash.
func _aim(end: Node3D) -> void:
	var dir: Vector3 = end.position - end.get_meta("root")
	dir.y = 0.0
	end.basis = Basis(Vector3.UP, atan2(dir.x, dir.z))

## Two different colours: a spark, and both spring back.
func _short(a: Node3D, b: Node3D) -> void:
	_busy = true
	PlayerManager.player.release_grabbed_object()
	AudioManager.play_sound(AudioManager.GetSpark())
	_flash((_tip(a) + _tip(b)) * 0.5)
	var tw := _rig.create_tween().set_parallel()
	for end: Node3D in [a, b]:
		tw.tween_property(end, "position", end.get_meta("home"), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void: _busy = false)

## The two reds: bare ends together, sparks, and the car's live.
func _join(a: Node3D, b: Node3D) -> void:
	_busy = true
	PlayerManager.player.release_grabbed_object()
	var mid := (_tip(a) + _tip(b)) * 0.5
	for end: Node3D in [a, b]:
		end.position += mid - _tip(end)
	AudioManager.play_sound(AudioManager.GetSocket(), -14)
	var tw := _rig.create_tween()
	for i in 3:
		tw.tween_callback(func() -> void:
			AudioManager.play_sound(AudioManager.GetSpark())
			_flash(mid))
		tw.tween_interval(0.3)
	tw.tween_callback(_finish)

func _finish() -> void:
	var arm := site
	if PlayerManager.Enemy:
		PlayerManager.Enemy.exit_stalking_mode()
	PlayerManager.minigameOne = false
	_close()
	if arm:
		load("res://Scripts/Minigames/GateHotwire.gd").lift(arm)
		PlayerManager.CharacterDialog("There, the gate arm's up.")
	else:
		PlayerManager.CharacterDialog(EventManager.hotwire_finished)
	AnimationManager.CarInteractRay.enabled = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	PlayerManager.MiniGameModeOff()
	PlayerManager.minigameOnePassed = true

## ---------------------------------------------------------------------
## The set
## ---------------------------------------------------------------------

func _build() -> void:
	var cam: Camera3D = get_parent()
	var at: Vector3
	if site:
		# at the arm's post, waist high, a step toward the player
		cam = PlayerManager.player.CAMERA
		_hidden = site
		at = site.global_position + Vector3.UP * 1.0
	else:
		var wheel: MeshInstance3D = PlayerManager.player.get_tree().current_scene.find_child("SteeringWheel", true, false)
		_hidden = wheel
		at = wheel.global_transform * wheel.get_aabb().get_center()
	_hidden.visible = false
	var ahead := at - cam.global_position
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length_squared() > 0.01 else -cam.global_basis.z.slide(Vector3.UP).normalized()
	if site:
		at -= ahead * 0.6
	_rig = Node3D.new()
	add_child(_rig)
	_rig.global_transform = Transform3D(Basis(ahead.cross(Vector3.UP), Vector3.UP, -ahead), at + Vector3.DOWN * 0.75 - ahead * 0.1)

	var view := Camera3D.new()
	_rig.add_child(view)
	view.position = Vector3(0, 0.95, 0.4)
	view.rotation_degrees.x = -68.0
	view.near = 0.02
	view.fov = 60.0
	view.current = true
	var lamp := OmniLight3D.new()
	_rig.add_child(lamp)
	lamp.position = Vector3(-0.3, 0.7, 0.3)
	lamp.light_color = Color(1.0, 0.85, 0.65)
	lamp.light_energy = 1.1
	lamp.omni_range = 2.0

	# the open underside of the dash: a dark tray, a metal bracket with its
	# screws, and the sleeve the wires come out of
	var plastic := WireCord.mat(Color(0.07, 0.07, 0.08))
	var metal := WireCord.mat(Color(0.25, 0.25, 0.27), 0.4, 0.6)
	_box(Vector3(2.2, 0.04, 1.7), Vector3(0, -0.09, 0), plastic)
	_box(Vector3(2.2, 0.3, 0.06), Vector3(0, 0.04, -0.7), plastic)
	_box(Vector3(1.5, 0.03, 0.1), Vector3(0, -0.06, -0.36), metal)
	for x: float in [-0.68, -0.3, 0.3, 0.68]:
		_box(Vector3(0.035, 0.02, 0.035), Vector3(x, -0.04, -0.36), WireCord.mat(Color(0.4, 0.4, 0.42), 0.4, 0.6))
	_box(Vector3(0.34, 0.14, 0.16), Vector3(0, -0.01, -0.62), WireCord.mat(Color(0.03, 0.03, 0.035)))

	# the reds are never side by side
	var order: Array = [["red", "blue", "yellow", "white", "red"], ["red", "blue", "white", "red", "yellow"],
		["blue", "red", "yellow", "white", "red"]].pick_random()
	var copper := WireCord.mat(WireCord.COPPER, 0.35, 0.5)
	for i in SLOTS.size():
		var color := WireCord.mat(COLORS[order[i]])
		var end := Node3D.new()
		end.add_to_group("grabbable")
		end.add_to_group("hotwire")
		end.set_meta("color", order[i])
		end.set_meta("root", Vector3((i - 2) * 0.055, 0.0, ROOT_Z))
		end.set_meta("home", SLOTS[i])
		_rig.add_child(end)
		end.position = SLOTS[i]
		_rod(end, 0.026, 0.16, 0.0, color)         # the part that's held
		_rod(end, 0.011, 0.08, TIP - 0.03, copper)  # the bare end
		end.set_meta("cord", WireCord.cord(_rig, 0.02, color))
		_aim(end)
		_ends.append(end)

## Lays a wire's cord along a curve from the dash to its end.
func _bend(end: Node3D) -> void:
	var from: Vector3 = end.get_meta("root")
	var to := end.position - end.basis.z * 0.07
	var pull := from.distance_to(to) * 0.4
	WireCord.bend(end.get_meta("cord"), from, Vector3(0, 0.05, pull), to, -end.basis.z * pull)

func _rod(parent: Node3D, radius: float, length: float, z: float, mat: Material) -> void:
	var mi := WireCord.rod(parent, radius, length, mat)
	mi.position.z = z
	mi.rotation_degrees.x = 90.0

func _box(size: Vector3, at: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(_rig, mesh, mat).position = at

func _part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## A blue-white flash where two bare ends touched.
func _flash(at: Vector3) -> void:
	var glow := WireCord.mat(Color(0.8, 0.9, 1.0))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.1
	var mi := _part(_rig, ball, glow)
	mi.position = at
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.85, 1.0)
	light.light_energy = 4.0
	light.omni_range = 1.5
	mi.add_child(light)
	light.position.y = 0.1
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3.ONE * 0.1, 0.2)
	tw.tween_property(light, "light_energy", 0.0, 0.2)
	tw.chain().tween_callback(mi.queue_free)
