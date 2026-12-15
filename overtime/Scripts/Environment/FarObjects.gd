## No Exit
## Overtime Studios
## Far Objects
## - attach(level, fog_end): stops drawing the level's objects once they're too
##   far off to make out: smaller than three dots on the 480-line screen, or
##   wholly behind the fog. Fewer things to draw is what web and phones need.
## - Only the picture is skipped (Godot's visibility range): scripts, physics,
##   sounds and events carry on. Enemies and anything else with a skeleton are
##   left alone, as is anything hidden or added after the level starts.

## An object is dropped when its longest diagonal is under about SMALLEST dots.
const SMALLEST := 3.0
## Dots per world unit, 1 unit away, at the narrowest view setting (60 degrees).
const DOTS := 240.0 / 0.577

static func attach(level: Node, fog_end: float = INF) -> void:
	for mesh: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.skin or mesh.visibility_range_end > 0.0 or not mesh.is_visible_in_tree():
			continue
		var size := (mesh.global_transform * mesh.get_aabb()).size.length()
		# (measured to its middle, so the fog has to cover its near side too)
		mesh.visibility_range_end = minf(size * DOTS / SMALLEST, fog_end + size / 2.0)
