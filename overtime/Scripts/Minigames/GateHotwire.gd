## No Exit
## Overtime Studios
## Gate Hotwire
## - Rogue mode's gate hot-wire (RogueRun.GATE_HOTWIRE): a click box over one
##   of the toll booth's boom arms (picked at random by place()). Clicking it
##   opens the hot-wire minigame there (HotWireGame.site); the two reds
##   touching lift the arm for good (lift). On the click-only layer, like the
##   power boxes.

extends Interactable

const CLICK_LAYER := 1 << 6
const GateArmEvent := preload("res://Scripts/Events/GateArmEvent.gd")
const EventSounds := preload("res://Scripts/Events/EventSounds.gd")

var arm: Node3D

## Puts the click box on a random boom arm of the level.
static func place(level: Node) -> void:
	var arms := level.find_children("BoomArm*", "Node3D", true, false)
	if arms.is_empty():
		push_warning("GateHotwire: no boom arm in the level")
		return
	var a: Node3D = arms.pick_random()
	var box := GateArmEvent.world_box(a)
	var click := StaticBody3D.new()
	click.name = "GateHotwire"
	click.set_script(load("res://Scripts/Minigames/GateHotwire.gd"))
	click.arm = a
	click.collision_layer = CLICK_LAYER
	click.collision_mask = 0
	click.has_outline = true
	click.mesh = a.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.mesh != null).front()
	click.add_to_group("gate_hotwire")
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = box.size + Vector3.ONE * 0.1
	shape.shape = b
	click.add_child(shape)
	level.add_child(click)
	click.global_position = box.get_center()

func _on_interacted(_body: Variant) -> void:
	if PlayerManager.minigameOne or PlayerManager.MinigameMode or not is_instance_valid(arm):
		return
	load("res://Scripts/Minigames/HotWireGame.gd").site = arm
	PlayerManager.minigameOne = true
	PlayerManager.MiniGameModeOn()

## Hot-wired: the arm goes up and stays up (GateArmEvent leaves it be).
static func lift(a: Node3D) -> void:
	for click in a.get_tree().get_nodes_in_group("gate_hotwire"):
		click.queue_free()
	a.set_meta("raised", true)
	var down := a.transform.basis
	var q_down := down.get_rotation_quaternion()
	var q_up := GateArmEvent.raised(a).get_rotation_quaternion()
	EventSounds.play_at(a.get_tree(), AudioManager.HoodOpen, a.global_position, -4.0, 35.0, 0.8)
	a.create_tween().tween_method(func(t: float) -> void:
		a.transform.basis = Basis(q_down.slerp(q_up, t)) * Basis.from_scale(down.get_scale()), 0.0, 1.0, 1.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
