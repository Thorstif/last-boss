class_name SpellFx
extends RefCounted
## Throwaway spell effects built from primitive meshes and CPU particles (safe for the web build's
## Compatibility renderer): bolts, arrows, a lobbed fireball, rings, shockwaves, sparkles, dust.
## Every node frees itself when done. Which look an ability gets comes from its tags, so a new or
## upgraded ability gets a sensible one without any art.

enum Style { BOLT, ARROW, FIREBALL, NOVA, WAVE, BLINK, LUNGE, MOTE, SMITE, PRAYER, TAUNT }

const ARCANE: Color = Color(0.78, 0.52, 1.0)
const FIRE: Color = Color(1.0, 0.55, 0.16)
const FROST: Color = Color(0.62, 0.9, 1.0)
const FORCE: Color = Color(0.72, 0.82, 1.0)
const HOLY: Color = Color(1.0, 0.9, 0.5)
const HEAL: Color = Color(0.55, 1.0, 0.6)
const ARROW_COLOR: Color = Color(1.0, 0.95, 0.82)
const TAUNT_COLOR: Color = Color(1.0, 0.36, 0.3)
const DUST: Color = Color(0.75, 0.7, 0.62)
const REFUSED: Color = Color(1.0, 0.3, 0.28)
const GOLD: Color = Color(1.0, 0.84, 0.4)
## Height above the floor that bolts fly at (about chest height on a unit).
const FLY_HEIGHT: float = 0.6
## Abilities whose tags alone do not say how they look.
const BY_ID: Dictionary[StringName, Style] = {&"aimed_shot": Style.ARROW, &"charge": Style.LUNGE}

static var _particle_mesh: SphereMesh


## The look of an ability, from its id or tags.
static func style_for(ability: AbilityDef) -> Style:
	if BY_ID.has(ability.id):
		return BY_ID[ability.id]
	var tags: Array[StringName] = ability.tags
	if tags.has(&"movement"):
		return Style.BLINK
	if tags.has(&"fire"):
		return Style.FIREBALL
	if tags.has(&"frost"):
		return Style.NOVA if ability.shape == AbilityDef.Shape.SELF else Style.BOLT
	if tags.has(&"force"):
		return Style.WAVE
	if tags.has(&"control"):
		return Style.TAUNT
	if tags.has(&"holy"):
		if _heals(ability):
			return Style.PRAYER if ability.shape == AbilityDef.Shape.SELF else Style.MOTE
		return Style.SMITE
	if tags.has(&"melee"):
		return Style.LUNGE
	if tags.has(&"ranged") or tags.has(&"physical"):
		return Style.ARROW
	return Style.BOLT


## The main colour of an ability's effect.
static func color_for(ability: AbilityDef) -> Color:
	var tags: Array[StringName] = ability.tags
	if tags.has(&"fire"):
		return FIRE
	if tags.has(&"frost"):
		return FROST
	if tags.has(&"force"):
		return FORCE
	if tags.has(&"control"):
		return TAUNT_COLOR
	if tags.has(&"holy"):
		return HEAL if _heals(ability) else HOLY
	if tags.has(&"arcane"):
		return ARCANE
	return ARROW_COLOR


## A glowing orb (or arrow) flying from `from` to `to` in `seconds`, lobbed `arc` high, trailing
## sparks. Frees itself on arrival.
static func fly(
		parent: Node3D, from: Vector3, to: Vector3, color: Color, seconds: float,
		arc: float = 0.0, arrow: bool = false, radius: float = 0.16) -> void:
	var shot := MeshInstance3D.new()
	if arrow:
		var shaft := BoxMesh.new()
		shaft.size = Vector3(0.05, 0.05, 0.42)
		shot.mesh = shaft
	else:
		var ball := SphereMesh.new()
		ball.radius = radius
		ball.height = radius * 2.0
		shot.mesh = ball
	shot.material_override = glow(color)
	parent.add_child(shot)
	shot.global_position = from
	if arrow and not from.is_equal_approx(to):
		shot.look_at(to, Vector3.UP)
	var trail := particles(color, 18, 0.28, radius * 0.5)
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.local_coords = false
	trail.initial_velocity_max = 0.2
	shot.add_child(trail)
	var path: Tween = shot.create_tween()
	path.tween_method(func(t: float) -> void:
		shot.global_position = from.lerp(to, t) + Vector3.UP * arc * sin(PI * t), 0.0, 1.0, seconds)
	path.tween_callback(shot.queue_free)


## A one-off spray of sparks at `at`.
static func burst(parent: Node3D, at: Vector3, color: Color, amount: int = 24, speed: float = 2.2) -> void:
	var sparks := particles(color, amount, 0.5, 0.2)
	sparks.initial_velocity_min = speed * 0.5
	sparks.initial_velocity_max = speed
	parent.add_child(sparks)
	sparks.global_position = at
	sparks.emitting = true
	_free_after(sparks, sparks.lifetime + 0.1)


## A flat ring that grows from `from_radius` to `to_radius` around `at` and fades.
static func ring(
		parent: Node3D, at: Vector3, color: Color, from_radius: float, to_radius: float,
		seconds: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 6
	var band := MeshInstance3D.new()
	band.mesh = torus
	var material := glow(color)
	band.material_override = material
	parent.add_child(band)
	band.global_position = at + Vector3.UP * 0.08
	band.scale = Vector3(from_radius, 0.12, from_radius)
	var grow: Tween = band.create_tween().set_parallel()
	grow.tween_property(band, "scale", Vector3(to_radius, 0.12, to_radius), seconds) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	grow.tween_property(material, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	grow.chain().tween_callback(band.queue_free)


## A shockwave sweeping through `points` in order: a ring and a puff at each.
static func wave(parent: Node3D, points: Array[Vector3], color: Color, seconds: float) -> void:
	var step: float = seconds / maxf(points.size(), 1)
	# The parent's own tween paces the rings, so nothing fires after the board is gone.
	var timeline: Tween = parent.create_tween()
	for point: Vector3 in points:
		timeline.tween_callback(func() -> void:
			ring(parent, point, color, 0.2, 0.55, step * 2.5)
			burst(parent, point + Vector3.UP * 0.2, color, 8, 1.2))
		timeline.tween_interval(step)


## A shaft of light that drops onto `at` from above (Smite), or rises from it (Prayer).
static func column(parent: Node3D, at: Vector3, color: Color, seconds: float, rising: bool = false) -> void:
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.22
	shaft.bottom_radius = 0.3
	shaft.height = 3.0
	shaft.radial_segments = 12
	var beam := MeshInstance3D.new()
	beam.mesh = shaft
	var material := glow(color)
	material.albedo_color.a = 0.75
	beam.material_override = material
	parent.add_child(beam)
	beam.global_position = at + Vector3.UP * (1.5 if rising else 4.5)
	var fall: Tween = beam.create_tween()
	if not rising:
		fall.tween_property(beam, "global_position:y", at.y + 1.5, seconds * 0.4).set_ease(Tween.EASE_IN)
	fall.tween_property(material, "albedo_color:a", 0.0, seconds * 0.6)
	fall.tween_callback(beam.queue_free)


## Little dust puff where something lands or slams; given a `width`, a cloud along a line that
## wide (x), as under the portcullis.
static func dust(parent: Node3D, at: Vector3, width: float = 0.0) -> void:
	var puff := particles(DUST, 14 + int(16.0 * width), 0.45 + 0.1 * minf(width, 2.0), 0.18 + 0.03 * minf(width, 2.0))
	if width > 0.0:  # along a line `width` wide (x), as under a falling gate
		puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		puff.emission_box_extents = Vector3(width * 0.5, 0.02, 0.1)
	puff.direction = Vector3.UP
	puff.spread = 80.0
	puff.initial_velocity_min = 0.6
	puff.initial_velocity_max = 1.4
	puff.gravity = Vector3(0, -2.0, 0)
	parent.add_child(puff)
	puff.global_position = at + Vector3.UP * 0.05
	puff.emitting = true
	_free_after(puff, puff.lifetime + 0.1)


static func _heals(ability: AbilityDef) -> bool:
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.HEAL:
			return true
	return false


## An unshaded, see-through material: effects glow without lights or post-processing.
## A red cross flashed on a tile that cannot be used: the tap was heard, but refused.
static func cross(parent: Node3D, at: Vector3) -> void:
	var mark := Node3D.new()
	var material: StandardMaterial3D = glow(REFUSED)
	for angle: float in [45.0, -45.0]:
		var box := BoxMesh.new()
		box.size = Vector3(0.72, 0.04, 0.13)
		var stroke := MeshInstance3D.new()
		stroke.mesh = box
		stroke.material_override = material
		stroke.rotation_degrees.y = angle
		mark.add_child(stroke)
	mark.position = at + Vector3.UP * 0.08
	mark.scale = Vector3.ONE * 0.5
	parent.add_child(mark)
	var tween: Tween = mark.create_tween()
	tween.tween_property(mark, "scale", Vector3.ONE, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_interval(0.2)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.25)
	tween.tween_callback(mark.queue_free)


static func glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.no_depth_test = false
	return material


static func particles(color: Color, amount: int, lifetime: float, size: float) -> CPUParticles3D:
	if _particle_mesh == null:
		_particle_mesh = SphereMesh.new()
		_particle_mesh.radius = 0.5
		_particle_mesh.height = 1.0
		_particle_mesh.radial_segments = 6
		_particle_mesh.rings = 3
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.vertex_color_use_as_albedo = true
		_particle_mesh.material = material
	var particles := CPUParticles3D.new()
	particles.mesh = _particle_mesh
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emitting = false
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.gravity = Vector3(0, -3.0, 0)
	particles.scale_amount_min = size * 0.6
	particles.scale_amount_max = size
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	particles.color_ramp = fade
	return particles


static func _free_after(node: Node, seconds: float) -> void:
	var timer: Tween = node.create_tween()
	timer.tween_interval(seconds)
	timer.tween_callback(node.queue_free)
