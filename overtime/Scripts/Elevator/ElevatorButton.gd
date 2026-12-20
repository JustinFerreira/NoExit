## No Exit
## Overtime Studios
## Last updated 1/20/26 by Justin Ferreira
## ElevatorButton Script
## - This script is for the button outside of the elevator
## it calls the elevator (lights up, a short wait, ding, doors) and during Loop1
## give a hint for tutorial

extends Interactable

const ElevatorRide = preload("res://Scripts/Elevator/ElevatorRide.gd")

@onready var door_collision: CSGBox3D = $"../ElevatorCollisions/DoorCollision"

var DoorOpen: bool = false;
var clickedrecent: bool = false

func _ready() -> void:
	# The button is part of the elevator model: outline it with the box that
	# sits over it (never drawn itself). Our own box is just the click area.
	$MeshInstance3D.visible = false
	visible = true
	use_outline_stand_in($"../ElevatorOutsideButtonFlash")
	super._ready()   # Interactable setup (click hookup, outline)
	AnimationManager.ElevatorDoorButtonAnimationPlayer = $"../ElevatorDoorButtonAnimationPlayer"
	AnimationManager.ActivateElevatorButtonAnimationPlayer()

func _on_interacted(_body: Variant) -> void:
	# Pressing the elevator button is done with the janitor too: from now on
	# he's only outlined while aimed at (the hover flash), not when close by.
	if is_instance_valid(PlayerManager.janitor):
		PlayerManager.janitor.mark_used()
	if EventManager.ElevatorDoorOpen:
		return
	if PlayerManager.has_item("Car Keys") and not clickedrecent:
		if not PlayerManager.talkToJanitor && PlayerManager.deaths < 2:
			clickedrecent = true
			_talk_then_ride()
			return
		clickedrecent = true
		ElevatorRide.press_call_button(mesh)
		_ride_cutscene()
	elif not PlayerManager.has_item("Car Keys"):
		PlayerManager.CharacterDialog(EventManager.elevator_no_keys)


## The elevator has come: ding, doors open.
func _open_doors() -> void:
	EventManager.ElevatorDoorOpen = true
	door_collision.translate(Vector3(0,3,0))
	AudioManager.play_sound(AudioManager.ElevatorDing)
	AudioManager.play_sound(AudioManager.ElevatorOpenDoor)
	AnimationManager.ElevatorDoorButtonAnimationPlayer.play("Take 001")

## How long into the janitor's talk the elevator arrives, and the most to wait
## for him to start talking before it comes anyway.
const ARRIVE_INTO_TALK := 3.0
const ARRIVE_LATEST := 12.0

## The first press with the keys: the button is pressed, the janitor comes over
## to talk, the elevator arrives while he's talking, and when he's done the
## ride starts - one long scene instead of two.
func _talk_then_ride() -> void:
	var light := ElevatorRide.press_call_button(mesh, 0.0)
	var janitor: Variant = PlayerManager.janitor
	janitor.talkToPlayer()
	UiManager.set_cursor_visible(false)
	var waited := 0.0
	while is_instance_valid(janitor) and not janitor.is_interacting and waited < ARRIVE_LATEST:
		await get_tree().create_timer(0.1, false).timeout
		waited += 0.1
	await get_tree().create_timer(ARRIVE_INTO_TALK, false).timeout
	light.queue_free()
	# the elevator's here before he's done: look straight at its doors, not back at the button
	if is_instance_valid(janitor) and janitor.is_interacting:
		janitor.view_back_to = door_collision.global_position
	_open_doors()
	# the ride starts once he's finished and the view is back on the elevator
	while PlayerManager.InAnimation:
		await get_tree().create_timer(0.1, false).timeout
	_ride_cutscene(true)

## The ride down, as a cutscene (see ElevatorRide): the player walks in, presses
## the panel and rides down. The garage elevator they arrive in ends it.
func _ride_cutscene(doors_open := false) -> void:
	var spawn := get_tree().current_scene.get_node_or_null("ElevatorSpawn") as Node3D
	var panel := get_node_or_null("../InsideButtons")
	if spawn == null or panel == null:
		# no marker to walk to: the player walks in and clicks themselves
		if not doors_open:
			await get_tree().create_timer(ElevatorRide.CALL_WAIT, false).timeout
			_open_doors()
		return
	await ElevatorRide.ride_in(self, spawn.global_transform, $"../ElevatorCollisions/DoorCollision",
		AnimationManager.ElevatorDoorButtonAnimationPlayer, panel, panel.start_ride,
		Callable() if doors_open else _open_doors)
