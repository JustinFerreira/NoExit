## No Exit
## Overtime Studios
## Event Decals (static helpers for garage events)
## - Marks drawn in code (no texture files): a shoe print, a handprint, a
##   puddle, a lit car window with someone sitting in it. Each is made once
##   (white with alpha - tint it with the material - except the window,
##   which has its own colours) and shared.
## - flat_mark(): a mark as a flat quad lying on something (floor, glass).
## - Parked cars: car_box (world box round its meshes), car_front (which way
##   it faces - the models face different ways in their files) and
##   side_window (the spot on its side window facing a point, found on the
##   car's own mesh so marks sit right on the glass).

const VanishWhenUnseen = preload("res://Scripts/Events/VanishWhenUnseen.gd")
const WET_SHADER := preload("res://Assets/Shaders/WetBlood.gdshader")

## The parked car models face different ways in their files (as ParkingGarage.gd).
const MODEL_FRONT := {
	"M_NPCar_Unwrapped": Vector3(0, 0, 1),
	"M_SUV_Unwrapped": Vector3(0, 0, 1),
	"M_Truck_Unwrapped": Vector3(-1, 0, 0),
}

## Where the front side window sits along each model (share of its length
## from the middle, + = to the front) - the pickup's cab is well forward.
const MODEL_WINDOW := {
	"M_NPCar_Unwrapped": 0.06,
	"M_SUV_Unwrapped": 0.1,
	"M_Truck_Unwrapped": 0.2,
}

static var _tex := {}
static var _faces := {}

## ---------------------------------------------------------------------
## Textures
## ---------------------------------------------------------------------

## A shoe print (sole and heel, toe up the texture), worn and patchy.
static func shoe_print() -> Texture2D:
	return _make("shoe", 48, 112)

## A handprint (fingers up), with a little smear running down from the palm.
static func hand_print() -> Texture2D:
	return _make("hand", 112, 128)

## A rough round puddle.
static func puddle() -> Texture2D:
	return _make("puddle", 128, 128)

## A side window lit from inside, with the dark shape of someone sitting in
## it (head and shoulders, a little forward of the middle).
static func lit_window() -> Texture2D:
	return _make("window", 160, 80)

## One pixel of a texture (u, v from 0 to 1, v down).
static func _paint(key: String, u: float, v: float, n: FastNoiseLite) -> Color:
	match key:
		"shoe":
			var a := maxf(_ellipse(u, v, 0.5, 0.3, 0.4, 0.27), _ellipse(u, v, 0.5, 0.8, 0.3, 0.16))
			a = maxf(a, _ellipse(u, v, 0.52, 0.55, 0.22, 0.2) * 0.8)
			a *= clampf(0.55 + n.get_noise_2d(u * 60.0, v * 140.0) * 0.9, 0.0, 1.0)
			return Color(1, 1, 1, a)
		"hand":
			var a := _ellipse(u, v, 0.5, 0.6, 0.2, 0.17)
			a = maxf(a, _capsule(u, v, Vector2(0.34, 0.63), Vector2(0.17, 0.45), 0.055))   # thumb
			a = maxf(a, _capsule(u, v, Vector2(0.39, 0.46), Vector2(0.33, 0.17), 0.045))
			a = maxf(a, _capsule(u, v, Vector2(0.47, 0.44), Vector2(0.45, 0.09), 0.048))
			a = maxf(a, _capsule(u, v, Vector2(0.55, 0.45), Vector2(0.58, 0.12), 0.046))
			a = maxf(a, _capsule(u, v, Vector2(0.62, 0.5), Vector2(0.7, 0.27), 0.04))
			# smear down from the heel of the hand
			if v > 0.7 and absf(u - 0.5) < 0.18:
				var streak := clampf(1.0 - absf(n.get_noise_2d(u * 40.0, 3.0)) * 6.0, 0.0, 1.0)
				a = maxf(a, streak * clampf(1.0 - (v - 0.7) / 0.3, 0.0, 1.0) * 0.8)
			a *= clampf(0.7 + n.get_noise_2d(u * 120.0, v * 120.0) * 0.8, 0.0, 1.0)
			return Color(1, 1, 1, a)
		"puddle":
			var d := Vector2(u - 0.5, v - 0.5)
			var ang := d.angle()
			var r := 0.36 + n.get_noise_2d(cos(ang) * 30.0, sin(ang) * 30.0) * 0.09
			return Color(1, 1, 1, clampf((r - d.length()) / 0.03, 0.0, 1.0) * 0.92)
		"window":
			# the window: rounded, the front (right) edge sloping back
			var top_front := lerpf(0.62, 0.95, v)
			var inside := clampf(minf(minf(u - 0.03, top_front - u), minf(v - 0.06, 0.97 - v)) / 0.03, 0.0, 1.0)
			if inside <= 0.0:
				return Color(0, 0, 0, 0)
			var glow := Color(1.0, 0.78, 0.45).lerp(Color(0.55, 0.32, 0.12), clampf(Vector2(u - 0.45, v - 0.2).length() * 1.4, 0.0, 1.0))
			var shape := _ellipse(u, v, 0.47, 0.4, 0.1, 0.26)                  # head
			shape = maxf(shape, _ellipse(u, v, 0.43, 1.05, 0.3, 0.38))       # shoulders
			shape = maxf(shape, _capsule(u, v, Vector2(0.47, 0.55), Vector2(0.45, 0.8), 0.065))   # neck
			var c := glow.lerp(Color(0.02, 0.015, 0.01), clampf(shape, 0.0, 1.0))
			c.a = inside
			return c
	return Color(1, 1, 1, 0)

static func _make(key: String, w: int, h: int) -> Texture2D:
	if _tex.has(key):
		return _tex[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = hash(key)
	n.frequency = 0.05
	for y in h:
		for x in w:
			img.set_pixel(x, y, _paint(key, (x + 0.5) / w, (y + 0.5) / h, n))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

## 1 inside the ellipse, fading to 0 just past its edge.
static func _ellipse(u: float, v: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var q := Vector2((u - cx) / rx, (v - cy) / ry).length()
	return clampf((1.0 - q) / 0.12, 0.0, 1.0)

static func _capsule(u: float, v: float, a: Vector2, b: Vector2, r: float) -> float:
	var p := Vector2(u, v)
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var d := p.distance_to(a + ab * t)
	return clampf((r - d) / 0.012, 0.0, 1.0)

## ---------------------------------------------------------------------
## Marks
## ---------------------------------------------------------------------

## A mark lying flat on a surface (mat carries its texture): a quad `size` (width, height) facing out
## along `normal` at `at`, its texture's top towards `up` (any direction
## along the surface). Lifted a hair off it.
static func flat_mark(mat: Material, at: Vector3, normal: Vector3, up: Vector3, size: Vector2) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var z := normal.normalized()
	var y := (up - z * up.dot(z)).normalized()
	if y.length() < 0.01:
		y = z.cross(Vector3.RIGHT).normalized()
	var x := y.cross(z).normalized()
	m.transform = Transform3D(Basis(x, y, z), at + z * 0.012)
	return m

## A see-through material for marks: `color` times the texture's alpha.
## Unshaded = it shows in the dark (blood, a lit window); shaded and
## glossy = wet (it catches the lights).
static func mark_material(tex: Texture2D, color: Color, unshaded: bool, gloss: float = 0.5) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.roughness = 1.0 - gloss
	mat.disable_receive_shadows = true
	return mat

## A wet liquid mark (blood, water): `color` times the texture's alpha (no
## texture = solid), glossy and rippling, and like an unshaded mark it shows
## in the dark. Tween its colour with "shader_parameter/albedo".
static func wet_material(tex: Texture2D, color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WET_SHADER
	mat.set_shader_parameter("albedo", color)
	if tex:
		mat.set_shader_parameter("mask", tex)
	return mat

## ---------------------------------------------------------------------
## Parked cars
## ---------------------------------------------------------------------

## Parked cars (the level's "Cars" groups) between `dist` from `from`, on
## that floor.
static func parked_cars(tree: SceneTree, from: Vector3, dist: Vector2) -> Array:
	var out := []
	var level := tree.current_scene
	if level == null:
		return out
	for cars in level.find_children("Cars", "", true, false):
		for deck in cars.get_children():
			for car in deck.get_children():
				if car is Node3D and car.is_visible_in_tree():
					var d: float = car.global_position.distance_to(from)
					if d >= dist.x and d <= dist.y and absf(car.global_position.y - from.y) < 2.5:
						out.append(car)
	return out

## The car's body mesh (the one in MODEL_FRONT), or null.
static func car_body(car: Node3D) -> MeshInstance3D:
	for m in car.find_children("*", "MeshInstance3D", true, false):
		if m.mesh and MODEL_FRONT.has(m.mesh.resource_path.get_file().get_basename()):
			return m
	return null

## World box round the car's body mesh.
static func car_box(car: Node3D) -> AABB:
	var body := car_body(car)
	if body == null:
		return AABB()
	return body.global_transform * body.get_aabb()

## The car's real length and width (world units, from its body's own box -
## a world box round an angled car is much bigger).
static func car_dims(car: Node3D) -> Vector2:
	var body := car_body(car)
	if body == null:
		return Vector2.ZERO
	var ab := body.get_aabb()
	var f: Vector3 = MODEL_FRONT[body.mesh.resource_path.get_file().get_basename()]
	var sc := body.global_basis.get_scale()
	var lx := ab.size.x * sc.x
	var lz := ab.size.z * sc.z
	return Vector2(absf(f.x) * lx + absf(f.z) * lz, absf(f.z) * lx + absf(f.x) * lz)

## Which way the car faces (flat, world).
static func car_front(car: Node3D) -> Vector3:
	var body := car_body(car)
	var f: Vector3 = body.global_basis * MODEL_FRONT[body.mesh.resource_path.get_file().get_basename()] if body else car.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD

## The front side window on the side of `car` facing `toward`:
## {pos, normal, front, length, height} (world), or {} if the ray misses the
## body. `shift` moves the spot along the car from the model's window
## (MODEL_WINDOW - share of its length, + = to the front) and `up` is how far
## up the car it is (share of its height).
static func side_window(car: Node3D, toward: Vector3, shift: float = 0.0, up: float = 0.78) -> Dictionary:
	var body := car_body(car)
	if body == null:
		return {}
	var along: float = MODEL_WINDOW.get(body.mesh.resource_path.get_file().get_basename(), 0.06) + shift
	var box := car_box(car)
	var front := car_front(car)
	var side := front.cross(Vector3.UP).normalized()
	var mid := box.get_center()
	if (toward - mid).dot(side) < 0.0:
		side = -side
	var dims := car_dims(car)
	var length := dims.x
	var width := dims.y
	var target := mid + front * (along * length)
	target.y = box.position.y + box.size.y * up
	var from := target + side * (width + 1.0)
	var hit := ray_mesh(body, from, -side)
	if hit.is_empty() or (hit.normal as Vector3).dot(side) < 0.3:
		return {}
	return {"pos": hit.pos, "normal": hit.normal, "front": front, "length": length, "height": box.size.y}

## The windscreen or rear window at the end of `car` facing `toward`:
## {pos, normal, front, width, height} (world), or {} if the ray misses or
## the glass there faces away. `up`: how far up the car (share of its height);
## `min_out`: how much the glass must face out along the car (raked windscreens are low).
static func end_window(car: Node3D, toward: Vector3, up: float = 0.74, min_out: float = 0.3) -> Dictionary:
	var body := car_body(car)
	if body == null:
		return {}
	var box := car_box(car)
	var front := car_front(car)
	var mid := box.get_center()
	var out := front if (toward - mid).dot(front) >= 0.0 else -front
	var dims := car_dims(car)
	var length := dims.x
	var width := dims.y
	var target := mid
	target.y = box.position.y + box.size.y * up
	var hit := ray_mesh(body, target + out * (length * 0.5 + 1.0), -out)
	if hit.is_empty() or (hit.normal as Vector3).dot(out) < min_out:
		return {}
	return {"pos": hit.pos, "normal": hit.normal, "front": front, "width": width, "height": box.size.y}

## Nearest hit of a ray on a mesh's own triangles (world): {pos, normal}.
static func ray_mesh(m: MeshInstance3D, from: Vector3, dir: Vector3) -> Dictionary:
	var key := m.mesh.get_rid().get_id()
	if not _faces.has(key):
		_faces[key] = m.mesh.get_faces()
	var faces: PackedVector3Array = _faces[key]
	var inv := m.global_transform.affine_inverse()
	var lf: Vector3 = inv * from
	var ld: Vector3 = (inv.basis * dir).normalized()
	var best := INF
	var best_pos := Vector3.ZERO
	var best_n := Vector3.ZERO
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var p: Variant = Geometry3D.ray_intersects_triangle(lf, ld, a, b, c)
		if p == null:
			continue
		var d: float = lf.distance_to(p)
		if d < best:
			best = d
			best_pos = p
			best_n = (b - a).cross(c - a)
	if best == INF:
		return {}
	var n: Vector3 = (m.global_basis.inverse().transposed() * best_n).normalized()
	if n.dot(dir) > 0.0:
		n = -n
	return {"pos": m.global_transform * best_pos, "normal": n}

## Is the point out of the player's view (so something can appear there)?
static func unseen(tree: SceneTree, at: Vector3) -> bool:
	return not VanishWhenUnseen.can_see(tree, at)
