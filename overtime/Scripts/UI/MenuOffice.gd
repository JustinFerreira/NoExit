@tool
extends Node3D
# The cubicle floor behind the main menu. Each piece is one MultiMesh, so the
# whole floor costs three draws per pass instead of hundreds of nodes.

const COLUMNS := 13
const ROWS := 14
const SPACING := Vector2(2.832, 5.0)
# Where each piece sits in a cubicle, the same as in Office_Fitted.
var pieces := {
	"Cubicles": Transform3D(Basis.from_scale(Vector3.ONE * 0.012), Vector3(0.496, 0.004, 0.457)),
	"Chairs": Transform3D(Vector3(0.000193, 0, -0.012), Vector3(0, 0.013764, 0), Vector3(0.013762, 0, 0.000222), Vector3(-0.132, 0, 0.627)),
	"Computers": Transform3D(Basis.from_scale(Vector3.ONE * 0.012), Vector3(-0.12, 1.26, -0.282)),
}


func _ready() -> void:
	for piece: String in pieces:
		var multi: MultiMesh = get_node(piece).multimesh
		multi.instance_count = COLUMNS * ROWS
		for i in COLUMNS * ROWS:
			# The camera's own cubicle is the middle one of the second row.
			var cell := Vector3((i % COLUMNS - COLUMNS / 2) * SPACING.x, 0, (1 - i / COLUMNS) * SPACING.y)
			multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, cell) * pieces[piece])
