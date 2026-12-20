## No Exit
## Overtime Studios
## Parking Garage Lights List
## - Put on the parking garage level: hands every light in the "Lights"
##   group to PlayerManager (ParkingGarageLights) for the blackout events.
## - Adds fill lights in spots the scene leaves too dark (copies of the
##   garage panels, so they buzz, flicker and black out like the rest).

extends Node3D

# name: [light to copy, local position]. The stairwell's own ceiling lights
# sit by the door, so its west landings were dark.
const FILL_LIGHTS := {
	"StairLandingLight0": ["GarageLight46", Vector3(-17.127, 4.9001, 44.717)],
	"StairLandingLight1": ["GarageLight46", Vector3(-17.127, 10.0282, 44.717)],
	"StairLandingLight2": ["GarageLight46", Vector3(-17.127, 15.15, 44.717)],
	# Top deck's west end was missing two of the panels the decks below have.
	"TopDeckLightWest": ["GarageLight159", Vector3(-90.4268, 15.1538, 45.5773)],
	"TopDeckLightWest2": ["GarageLight161", Vector3(-63.6268, 15.1538, 45.5773)],
	# Deck 2 pickup by the middle ramp's railing sat between panel rows.
	"TruckRampLight": ["GarageLight178", Vector3(-10.0268, 4.9001, -1.7827)],
}

# Panels stuck slanted on the underside of a stair flight; they looked wrong.
const REMOVED_LIGHTS := ["GarageLight409"]

func _ready() -> void:
	for n: String in REMOVED_LIGHTS:
		var l := get_node_or_null("Lights/" + n)
		if l:
			l.free()
	_add_fill_lights()
	PlayerManager.ParkingGarageLights = get_tree().get_nodes_in_group("Lights")

func _add_fill_lights() -> void:
	for n: String in FILL_LIGHTS:
		var src := get_node_or_null("Lights/" + FILL_LIGHTS[n][0]) as Node3D
		if src == null:
			continue
		var light := src.duplicate() as Node3D
		light.name = n
		src.get_parent().add_child(light)
		light.position = FILL_LIGHTS[n][1]
