## No Exit
## Overtime Studios
## Blood Styles
## - How a blood fall comes down: STREAM (a steady thin pour), DRIP (a few fat
##   slow drops) and SPRAY (a wide burst of fine droplets). Each time an event
##   starts its blood, start() picks one of the 7 mixes of these at random
##   (blood thrown upward never drips, so it gets one of the 3 without DRIP). The
##   scene's own `blood` particles play the first style; every other style gets
##   its own emitter as a child of it, sharing its blood spots.

extends RefCounted

enum { STREAM = 1, DRIP = 2, SPRAY = 4 }

const EXTRA_META := &"blood_style_extra"

## Starts `blood` (and any extra emitters) in a random mix of styles.
## `mix` is for tests: a sum of STREAM/DRIP/SPRAY; 0 picks at random.
static func start(blood: GPUParticles3D, mix := 0) -> void:
	_clear(blood)
	if not blood.has_meta(&"base_process"):
		blood.set_meta(&"base_process", blood.process_material)
		blood.set_meta(&"base_material", blood.material_override)
		blood.set_meta(&"base_amount", blood.amount)
	if mix <= 0:
		# Thrown upward, fat drips look wrong: only stream and spray. (Masking
		# 1..7 this way still leaves every allowed mix equally likely.)
		var allowed := STREAM | SPRAY if _thrown_up(blood) else STREAM | DRIP | SPRAY
		while mix == 0:
			mix = randi_range(1, 7) & allowed
	var emitters: Array[GPUParticles3D] = []
	for style in [STREAM, DRIP, SPRAY]:
		if mix & style:
			var p := blood if emitters.is_empty() else _extra(blood)
			_apply(p, blood, style)
			emitters.append(p)
	for p in emitters:
		p.restart()
		p.emitting = true

## Stops the blood; drops already falling finish their fall.
static func stop(blood: GPUParticles3D) -> void:
	blood.emitting = false
	for c in blood.get_children():
		if c.has_meta(EXTRA_META):
			c.emitting = false

static func _thrown_up(blood: GPUParticles3D) -> bool:
	var base: ParticleProcessMaterial = blood.get_meta(&"base_process")
	return base.initial_velocity_max > 0.0 and (blood.global_basis * base.direction).normalized().y > 0.5

static func _clear(blood: GPUParticles3D) -> void:
	for c in blood.get_children():
		if c.has_meta(EXTRA_META):
			blood.remove_child(c)
			c.queue_free()

static func _extra(blood: GPUParticles3D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.set_meta(EXTRA_META, true)
	p.draw_pass_1 = blood.draw_pass_1
	p.cast_shadow = blood.cast_shadow
	p.visibility_aabb = blood.visibility_aabb
	p.collision_base_size = blood.collision_base_size
	blood.add_child(p)   # inherits the scene's scale and visibility
	if not blood.sub_emitter.is_empty():
		p.sub_emitter = p.get_path_to(blood.get_node(blood.sub_emitter))
	return p

static func _apply(p: GPUParticles3D, blood: GPUParticles3D, style: int) -> void:
	var base: ParticleProcessMaterial = blood.get_meta(&"base_process")
	var pm := base.duplicate() as ParticleProcessMaterial
	var mat := (blood.get_meta(&"base_material") as ShaderMaterial).duplicate() as ShaderMaterial
	# Aim along the scene's own throw, or straight down when it only lets drops fall.
	if base.initial_velocity_max <= 0.0:
		pm.direction = (blood.global_basis.inverse() * Vector3.DOWN).normalized()
	var v := base.initial_velocity_max
	var amount: int = blood.get_meta(&"base_amount")
	p.lifetime = 1.0
	p.randomness = 0.0
	match style:
		STREAM:
			p.amount = amount * 2
			pm.spread = 0.8
			pm.initial_velocity_min = v + 1.0
			pm.initial_velocity_max = v + 1.5
			pm.scale_min = 1.0
			pm.scale_max = 1.6
			_shape(mat, 1.0, 0.1, 1.0, 4.0)
		DRIP:
			p.amount = maxi(amount / 10, 4)
			p.lifetime = 1.6
			p.randomness = 1.0
			pm.spread = 3.0
			pm.scale_min = 1.0
			pm.scale_max = 1.8
			_shape(mat, 1.0, 0.15, 1.1, 1.3)
		SPRAY:
			p.amount = amount
			pm.spread = 40.0
			pm.initial_velocity_min = v + 2.0
			pm.initial_velocity_max = v + 5.0
			pm.scale_min = 0.8
			pm.scale_max = 1.6
			_shape(mat, 0.7, 0.4, 1.2, 1.0)
	p.process_material = pm
	p.material_override = mat

## Drop look in the Blood shader: share showing a main drop, share of side
## drops, main drop size, and how tall it is drawn.
static func _shape(mat: ShaderMaterial, main: float, side: float, size: float, stretch: float) -> void:
	mat.set_shader_parameter("main_chance", main)
	mat.set_shader_parameter("side_chance", side)
	mat.set_shader_parameter("drop_size", size)
	mat.set_shader_parameter("stretch", stretch)
