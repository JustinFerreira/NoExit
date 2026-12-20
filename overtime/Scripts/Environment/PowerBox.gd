## No Exit
## Overtime Studios
## Power Box (blackout rounds - GarageBlackout.gd)
## - A grey breaker box on a wall or pillar with a lever and a small lamp:
##   red while its deck is dark (glowing, so it can be found in the dark),
##   green once thrown. Clicking it brings the power back on one deck
##   (GarageBlackout.pick_deck_for, chosen the first time); clicking it again,
##   or the breaker (Breaker.gd), cuts it - then it's red and can be thrown again.
## - Built in code by GarageBlackout (build); on the click-only layer, like
##   the dead bodies.

extends Interactable

const CLICK_LAYER := 1 << 6
const RED := Color(1.0, 0.1, 0.05)
const GREEN := Color(0.2, 1.0, 0.3)

## The deck it's on, and the deck it powers (-1 = not thrown yet).
var deck := 0
var target := -1
var blackout: Node

var _lamp_mat: StandardMaterial3D
var _glow: OmniLight3D
var _lever: MeshInstance3D
var _unit := 1.0

## Makes the box (size by the player's scale - see LootSpots).
func build(unit: float) -> void:
	_unit = unit
	var size := Vector3(0.7, 1.0, 0.22) * unit
	var body := MeshInstance3D.new()
	body.name = "Box"
	var bm := BoxMesh.new()
	bm.size = size
	body.mesh = bm
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.32, 0.34, 0.33)
	grey.roughness = 0.6
	grey.metallic = 0.4
	body.material_override = grey
	body.position = Vector3(0.0, 0.0, size.z * 0.5)
	add_child(body)
	_lever = MeshInstance3D.new()
	_lever.name = "Lever"
	var lm := BoxMesh.new()
	lm.size = Vector3(0.08, 0.32, 0.08) * unit
	_lever.mesh = lm
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.05)
	_lever.material_override = black
	add_child(_lever)
	var lamp := MeshInstance3D.new()
	lamp.name = "Lamp"
	var sm := SphereMesh.new()
	sm.radius = 0.07 * unit
	sm.height = 0.14 * unit
	lamp.mesh = sm
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_mat.emission_enabled = true
	lamp.material_override = _lamp_mat
	lamp.position = Vector3(-size.x * 0.3, size.y * 0.35, size.z + 0.02 * unit)
	add_child(lamp)
	# a little glow round it, so it can be found in the dark
	_glow = OmniLight3D.new()
	_glow.omni_range = 1.6 * unit
	_glow.light_energy = 0.8
	_glow.shadow_enabled = false
	_glow.position = lamp.position + Vector3(0.0, 0.0, 0.15 * unit)
	add_child(_glow)
	# click box
	collision_layer = CLICK_LAYER
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size + Vector3.ONE * 0.1 * unit
	shape.shape = b
	shape.position = body.position
	add_child(shape)
	has_outline = true
	mesh = body
	_setup_outline()
	_show(false)

func _show(on: bool) -> void:
	var c := GREEN if on else RED
	_lamp_mat.albedo_color = c
	_lamp_mat.emission = c
	_glow.light_color = c
	# lever up = on
	var z := 0.22 * _unit + 0.04 * _unit
	_lever.position = Vector3(0.12 * _unit, (0.12 if on else -0.12) * _unit, z)
	_lever.rotation.x = -0.5 if on else 0.5

func is_on() -> bool:
	return target >= 0 and is_instance_valid(blackout) and blackout.deck_lit(target)

func _on_interacted(_body: Variant) -> void:
	if not is_instance_valid(blackout):
		return
	if is_on():   # flip it back off
		cut()
		return
	if target < 0:
		target = blackout.pick_deck_for(deck)
		if target < 0:
			UiManager.say("Nothing happens - the power's already back everywhere.")
			return
	blackout.restore_deck(target)
	_show(true)
	mark_success()
	AudioManager.play_sound(AudioManager.Thud4)
	AudioManager.play_sound(AudioManager.GetSpark())
	if target == deck:
		PlayerManager.Hint("The lights on this level come back on.", 4.0)
	else:
		PlayerManager.Hint("Somewhere, the lights on %s come back on." % blackout.deck_name(target), 4.0)

## Pulled (by the breaker or the player): its deck goes dark again.
func cut() -> void:
	if not is_on():
		return
	blackout.cut_deck(target)
	_show(false)
	var s := AudioStreamPlayer3D.new()
	s.stream = AudioManager.Thud4
	s.bus = "SFX"
	s.max_distance = 30.0
	add_child(s)
	s.play()
	s.finished.connect(s.queue_free)
