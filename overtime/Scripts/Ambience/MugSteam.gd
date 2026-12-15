## No Exit
## Overtime Studios
## Mug Steam
## - attach(level): coffee with steam off it in one in every HOT_ONE_IN of
##   the mugs standing on the office's desks, and in the player's own in the
##   story (rogue mode's is empty: "could really use a coffee"). The mug
##   models are empty, so a mug without coffee added here never steams.
## - The steam is a single quad with MugSteam.gdshader (see there), only
##   drawn within SEEN_WITHIN. Both are children of the mug so they go with it.

const SHADER := preload("res://Assets/Shaders/MugSteam.gdshader")
const MUG_FOLDER := "res://Assets/Environments/Office/Mug/"
const HOT_ONE_IN := 4
## World units (1.8 to the metre).
const SIZE := Vector2(0.26, 0.6)
const SEEN_WITHIN := 8.0
const COFFEE_COLOR := Color(0.09, 0.045, 0.02)
## How full, as a share of the mug's height.
const FULL := 0.78
## The models' inside wall, as a share of their outside (both are octagons).
const INSIDE := 0.84

static func attach(level: Node) -> void:
	var quad := QuadMesh.new()
	quad.size = SIZE
	quad.center_offset = Vector3(0, SIZE.y / 2.0, 0)
	quad.material = ShaderMaterial.new()
	quad.material.shader = SHADER
	quad.material.set_shader_parameter("fade_end", SEEN_WITHIN)
	var coffee := CylinderMesh.new()
	coffee.top_radius = 1.0
	coffee.bottom_radius = 1.0
	coffee.height = 0.01
	coffee.radial_segments = 8
	coffee.rings = 0
	coffee.material = StandardMaterial3D.new()
	coffee.material.albedo_color = COFFEE_COLOR
	coffee.material.roughness = 0.25
	var n := 0
	for mug: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if mug.mesh == null or not mug.mesh.resource_path.begins_with(MUG_FOLDER):
			continue
		var item := mug.get_child(0) as ExaminableItem if mug.get_child_count() > 0 else null
		if item:
			if not RogueRun.active and item.name == "Mug1A":
				_fill(mug, coffee, quad)
				# in the mug's outline too, or a line is drawn round the coffee
				if item._mask_material:
					item._masks.append(OutlineManager.create_mask(mug.get_node("Coffee"), item._mask_material))
				item.examine_started.connect(_examined.bind(mug, item))
				item.examine_ended.connect(_put_back.bind(mug))
			continue
		if mug.global_basis.y.normalized().y < 0.95:
			continue   # tipped over
		n += 1
		if n % HOT_ONE_IN == 0:
			_fill(mug, coffee, quad)

static func _fill(mug: MeshInstance3D, coffee_mesh: Mesh, quad: QuadMesh) -> void:
	# the model's origin is the middle of its base, its handle is towards +x
	var box := mug.mesh.get_aabb()
	var coffee := MeshInstance3D.new()
	coffee.name = "Coffee"
	coffee.mesh = coffee_mesh
	coffee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coffee.visibility_range_end = SEEN_WITHIN * 2.0
	mug.add_child(coffee)
	coffee.position.y = box.end.y * FULL
	coffee.scale = Vector3(-box.position.x * INSIDE, 1.0, -box.position.x * INSIDE)
	var steam := MeshInstance3D.new()
	steam.name = "Steam"
	steam.mesh = quad
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.visibility_range_end = SEEN_WITHIN + 0.5
	mug.add_child(steam)
	steam.position.y = coffee.position.y
	steam.scale = Vector3.ONE / mug.global_basis.get_scale()   # world-sized

## The mug is hidden while a copy of it is looked at: the coffee goes into
## the copy, and the steam waits.
static func _examined(mug: MeshInstance3D, item: ExaminableItem) -> void:
	var coffee: MeshInstance3D = mug.get_node("Coffee")
	if not item._exam_mesh.has_node("Coffee"):
		var copy := coffee.duplicate()
		for mask in copy.get_children():
			mask.free()
		copy.layers = item._exam_mesh.layers
		item._exam_mesh.add_child(copy)
	coffee.hide()
	mug.get_node("Steam").hide()

static func _put_back(mug: MeshInstance3D) -> void:
	mug.get_node("Coffee").show()
	mug.get_node("Steam").show()
