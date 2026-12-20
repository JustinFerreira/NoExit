## No Exit
## Overtime Studios
## Battery Wire (base for WirePositive / WireNegative)
## - One of the two cables in the battery minigame. The player drags it
##   (group "grabbable"); touching its own battery terminal connects it
##   (PlayerManager.TestConnection checks if both are on). Touching the wrong
##   terminal or the other wire sparks and snaps it back; a reset zone (the
##   white spots) sparks and knocks it back a little.
## - Both come out of one place at the back of the engine bay and stretch from
##   there as they're pulled (WireCord.gd, like the hot-wire's); the wire's own
##   spot is its bare copper end. Once on its terminal it stays there.
## - WirePositive.gd / WireNegative.gd just pick which side this is.

extends StaticBody3D

const WireCord := preload("res://Scripts/Minigames/WireCord.gd")

## true = the positive (red) wire, false = the negative one.
var positive: bool = true
## Where it snaps back to after a spark (where it was last picked up from).
var original_position: Vector3
## Held this close (metres, level) to its own terminal, it jumps on.
const SNAP := 0.16
## How far a white spot knocks it back.
const KNOCK_BACK := 0.3
## The held part's middle, back from the copper end.
const GRIP := 0.15
## What touches spots / terminals / the other wire: a ball this big (metres)
## round the copper end (the modelled hitbox reached well past the wire).
const HIT := 0.035
## Where the wires come out, from halfway between them (the car's own way round).
const ROOT := Vector3(0.0, 0.2, -0.3)

var _cord: Array[MeshInstance3D] = []
var _root := Vector3.INF
var _out := Vector3.ZERO   # the way they come out: towards the player

func _ready() -> void:
	# hidden until the hood is open (AnimationManager shows the battery and
	# both wires when it finishes opening) - otherwise they poke out through
	# the closed hood
	visible = false
	var side := "Positive" if positive else "Negative"
	AnimationManager.set("Wire%sFlash" % side, get_node("Wire%sFlash" % side))
	AnimationManager.loop_animation($AnimationPlayer, "Wire%sFlash" % side)
	if positive:
		PlayerManager.PositiveWire = self
	else:
		PlayerManager.NegativeWire = self
	_build()
	$Area3D.body_entered.connect(_on_area_body_entered)
	original_position = global_position
	if not is_in_group("grabbable"):
		add_to_group("grabbable")

func _build() -> void:
	var color := WireCord.mat(Color(0.75, 0.04, 0.03) if positive else Color(0.06, 0.06, 0.065))
	for mesh: MeshInstance3D in [$MeshInstance3D, _own_flash()]:
		mesh.position.x = -GRIP
		mesh.scale = Vector3(0.5, 1.0, 0.5)
	$MeshInstance3D.material_override = color
	var ball := SphereShape3D.new()
	ball.radius = HIT
	$Area3D/CollisionShape3D2.shape = ball
	$Area3D/CollisionShape3D2.transform = Transform3D.IDENTITY
	var tip := WireCord.rod(self, 0.014, 0.1, WireCord.mat(WireCord.COPPER, 0.35, 0.5))
	tip.rotation_degrees.z = 90.0
	_cord = WireCord.cord(self, 0.022, color)
	for rod in _cord:
		rod.top_level = true   # laid out in the world, not turned with the end

## Keeps the end pointing away from where the wire comes out, with the cord
## stretched between the two.
func _process(_delta: float) -> void:
	if not visible:
		return
	if _root == Vector3.INF:
		# the first time they're shown: the car is in its spot for this round
		var other: Node3D = PlayerManager.NegativeWire if positive else PlayerManager.PositiveWire
		_root = (global_position + other.global_position) * 0.5 + global_basis * (ROOT + Vector3(0.05 if positive else -0.05, 0, 0))
		_out = global_basis.z
		if positive:
			# the sleeve they both come out of
			var sleeve := MeshInstance3D.new()
			sleeve.mesh = BoxMesh.new()
			sleeve.mesh.size = Vector3(0.24, 0.12, 0.12)
			sleeve.material_override = WireCord.mat(Color(0.03, 0.03, 0.035))
			sleeve.top_level = true
			sleeve.transform = Transform3D(global_basis, _root - global_basis.x * 0.05)
			add_child(sleeve)
	var away := (global_position - _root) * Vector3(1, 0, 1)
	if away.length() > 0.01:
		away = away.normalized()
		global_basis = Basis(away, Vector3.UP, away.cross(Vector3.UP))
	var to := global_position - global_basis.x * (GRIP + 0.1)
	var pull := _root.distance_to(to) * 0.4
	WireCord.bend(_cord, _root, (_out + Vector3.UP) * pull, to, (Vector3.UP * 0.6 - global_basis.x) * pull)

func _on_area_body_entered(body: Node) -> void:
	if body.is_in_group("battery_minigame"):
		handle_collision(body)

func _physics_process(_delta: float) -> void:
	var player: Variant = PlayerManager.player
	if not is_instance_valid(player) or player.grabbed_object != self or not is_instance_valid(PlayerManager.Battery):
		return
	var terminal: Node3D = PlayerManager.Battery.get_node("PositiveBattery" if positive else "NegativeBattery")
	var off := terminal.global_position - global_position
	if Vector2(off.x, off.z).length() < SNAP:
		handle_collision(terminal)

func _connected() -> bool:
	return PlayerManager.PositiveConnected if positive else PlayerManager.NegativeConnected

func _other_connected() -> bool:
	return PlayerManager.NegativeConnected if positive else PlayerManager.PositiveConnected

## This wire's flash, its battery terminal's flash, and the other wire's flash.
func _own_flash() -> Node3D:
	return AnimationManager.WirePositiveFlash if positive else AnimationManager.WireNegativeFlash
func _terminal_flash() -> Node3D:
	return AnimationManager.PositiveBatteryFlash if positive else AnimationManager.NegativeBatteryFlash
func _other_flash() -> Node3D:
	return AnimationManager.WireNegativeFlash if positive else AnimationManager.WirePositiveFlash

## Reacts to touching a battery terminal, a reset zone or the other wire.
func handle_collision(colliding_body: Node) -> void:
	if _connected():
		return
	var own_terminal := "PositiveBattery" if positive else "NegativeBattery"
	var wrong_terminal := "NegativeBattery" if positive else "PositiveBattery"
	var other_wire := "WireNegative" if positive else "WirePositive"
	if colliding_body.name == own_terminal:
		AudioManager.play_sound(AudioManager.GetSocket(), -24)
		PlayerManager.player.grabbed_object = null
		if positive:
			PlayerManager.PositiveConnected = true
		else:
			PlayerManager.NegativeConnected = true
		PlayerManager.TestConnection()
		if not _other_connected():
			_other_flash().visible = true
		_terminal_flash().visible = false
		remove_from_group("grabbable")
		remove_from_group("battery_minigame")
		global_position = Vector3(colliding_body.global_position.x, global_position.y, colliding_body.global_position.z)
	if colliding_body.name == other_wire or (colliding_body.name == wrong_terminal and not _connected()):
		_spark_and_reset(original_position)
	elif colliding_body.is_in_group("resetzone") and not _connected():
		_spark_and_reset(global_position.move_toward(original_position, KNOCK_BACK))

## Spark, a line of dialog, and the wire drops back to `to`.
func _spark_and_reset(to: Vector3) -> void:
	AnimationManager.HideResetZones()
	PlayerManager.CharacterDialog(EventManager.battery_minigame_resetzone)
	AudioManager.play_sound(AudioManager.GetSpark())
	PlayerManager.player.grabbed_object = null
	global_position = to
	_terminal_flash().visible = false
	_own_flash().visible = true
	if not _other_connected():
		_other_flash().visible = true

## Already on its terminal (left the garage, or a saved game): back on it.
func restore_connected() -> void:
	if not _connected() or not is_instance_valid(PlayerManager.Battery):
		return
	var terminal: Node3D = PlayerManager.Battery.get_node("PositiveBattery" if positive else "NegativeBattery")
	remove_from_group("grabbable")
	remove_from_group("battery_minigame")
	global_position = Vector3(terminal.global_position.x, global_position.y, terminal.global_position.z)
	_own_flash().visible = false

## Remembers where it is now as the spot to snap back to.
func SetOriginalPos() -> void:
	original_position = global_position
