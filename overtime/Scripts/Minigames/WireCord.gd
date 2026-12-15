## No Exit
## Overtime Studios
## Wire Cord
## - The wires of the hot-wire and battery minigames: round rods, and a cord of
##   them that stays fixed at one end and stretches to wherever the other end
##   is pulled.

extends RefCounted

const COPPER := Color(0.85, 0.45, 0.2)
const SEGMENTS := 10

## A cord's rods, for bend() to lay out.
static func cord(parent: Node3D, radius: float, mat: Material) -> Array[MeshInstance3D]:
	var rods: Array[MeshInstance3D] = []
	for i in SEGMENTS:
		rods.append(rod(parent, radius, 1.0, mat))
	return rods

## Lays a cord along a curve between two points (in the rods' own space),
## setting off along `lead` and arriving from `back`.
static func bend(rods: Array, from: Vector3, lead: Vector3, to: Vector3, back: Vector3) -> void:
	var last := from
	for i in rods.size():
		var p := from.bezier_interpolate(from + lead, to + back, to, (i + 1.0) / rods.size())
		var d := p - last
		if d.length() > 0.001:
			# the rod's length is its own Y; a little over, so the joints close
			var y := d.normalized()
			var x := y.cross(Vector3.UP).normalized()
			rods[i].transform = Transform3D(Basis(x, y * d.length() * 1.15, x.cross(y)), (p + last) * 0.5)
		last = p

static func rod(parent: Node3D, radius: float, length: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	mesh.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func mat(color: Color, roughness: float = 0.8, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m
