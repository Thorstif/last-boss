class_name SpellFx
extends RefCounted
## Throwaway spell effects built from primitive meshes and CPU particles (safe for the web build's
## Compatibility renderer): bolts, arrows, a lobbed fireball, rings, shockwaves, sparkles, dust.
## Every node frees itself when done. Which look an ability gets comes from its tags, so a new or
## upgraded ability gets a sensible one without any art.
##
## What makes them glow: one small soft-dot texture, drawn additively. Sparks are soft dots, not
## solid balls; orbs carry a halo; hits flash. Light on the floor is faked with flat soft dots
## lying on it (under a flying orb, where a spell lands), so no real lights are added: those
## would cost every lit surface on a phone and compile new shaders mid-fight.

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
## Embers drifting up after fire: deeper than the flames.
const EMBER: Color = Color(1.0, 0.42, 0.12)
## Height above the floor that bolts fly at (about chest height on a unit).
const FLY_HEIGHT: float = 0.6
## How far toward white a glowing core is drawn: hot in the middle, coloured at the edge.
const CORE_WHITENESS: float = 0.55
## Abilities whose tags alone do not say how they look.
const BY_ID: Dictionary[StringName, Style] = {&"aimed_shot": Style.ARROW, &"charge": Style.LUNGE}

static var _particle_mesh: SphereMesh
## A soft white dot fading to clear at its edge: halos, sparks and floor light all use it.
static var _soft_dot: GradientTexture2D
## Sparks: a camera-facing quad of the soft dot, drawn additively, tinted per particle.
static var _spark_mesh: QuadMesh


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
## sparks. An orb has a hot core, a halo, and a patch of light sliding along the floor under it.
## Frees itself on arrival.
static func fly(
		parent: Node3D, from: Vector3, to: Vector3, color: Color, seconds: float,
		arc: float = 0.0, arrow: bool = false, radius: float = 0.16) -> void:
	var shot := MeshInstance3D.new()
	if arrow:
		var shaft := BoxMesh.new()
		shaft.size = Vector3(0.05, 0.05, 0.42)
		shot.mesh = shaft
		shot.material_override = glow(color)
	else:
		var ball := SphereMesh.new()
		ball.radius = radius * 0.7
		ball.height = radius * 1.4
		ball.radial_segments = 12
		ball.rings = 6
		shot.mesh = ball
		shot.material_override = glow(color.lerp(Color.WHITE, CORE_WHITENESS))
	parent.add_child(shot)
	shot.global_position = from
	if arrow and not from.is_equal_approx(to):
		shot.look_at(to, Vector3.UP)
	var light: MeshInstance3D = null
	if not arrow:
		shot.add_child(_soft_quad(color, radius * 5.0, true))
		light = _soft_quad(Color(color, 0.6), 1.2, false)
		parent.add_child(light)
	var trail := sparks(color, 24 if not arrow else 12, 0.32, radius * (1.4 if not arrow else 0.8))
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.local_coords = false
	trail.initial_velocity_max = 0.25
	trail.gravity = Vector3.ZERO
	shot.add_child(trail)
	trail.emitting = true  # only once in the tree: it emits in world space
	var path: Tween = shot.create_tween()
	path.tween_method(func(t: float) -> void:
		shot.global_position = from.lerp(to, t) + Vector3.UP * arc * sin(PI * t)
		if light != null:
			light.global_position = Vector3(shot.global_position.x, 0.03, shot.global_position.z), 0.0, 1.0, seconds)
	path.tween_callback(shot.queue_free)
	if light != null:
		path.tween_callback(light.queue_free)


## A one-off spray of glowing sparks at `at`, with a flash.
static func burst(parent: Node3D, at: Vector3, color: Color, amount: int = 24, speed: float = 2.2) -> void:
	var spray := sparks(color, amount, 0.5, 0.32)
	spray.initial_velocity_min = speed * 0.5
	spray.initial_velocity_max = speed
	parent.add_child(spray)
	spray.global_position = at
	spray.emitting = true
	_free_after(spray, spray.lifetime + 0.1)
	flash(parent, at, color, 0.5 + amount * 0.02, 0.2)


## A quick soft flash at `at`: a halo `size` across that swells and fades in `seconds`.
static func flash(parent: Node3D, at: Vector3, color: Color, size: float, seconds: float) -> void:
	var halo: MeshInstance3D = _soft_quad(color, size, true)
	parent.add_child(halo)
	halo.global_position = at
	var fade: Tween = halo.create_tween().set_parallel()
	fade.tween_property(halo, "scale", Vector3.ONE * 1.6, seconds).set_ease(Tween.EASE_OUT)
	fade.tween_property(halo.material_override, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	fade.chain().tween_callback(halo.queue_free)


## Light pooling on the floor at `at`, `radius` wide, fading over `seconds` (where a spell lands).
static func floor_light(parent: Node3D, at: Vector3, color: Color, radius: float, seconds: float) -> void:
	var pool: MeshInstance3D = _soft_quad(Color(color, 0.7), radius * 2.0, false)
	parent.add_child(pool)
	pool.global_position = Vector3(at.x, 0.03, at.z)
	var fade: Tween = pool.create_tween()
	fade.tween_property(pool.material_override, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	fade.tween_callback(pool.queue_free)


## Motes of light drawn in to `at` over `seconds`: a spell gathering in the caster's hands.
static func gather(parent: Node3D, at: Vector3, color: Color, seconds: float) -> void:
	var motes := sparks(color, 14, seconds, 0.22)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	motes.emission_sphere_radius = 0.55
	motes.spread = 0.0
	motes.initial_velocity_min = 0.0
	motes.initial_velocity_max = 0.0
	motes.radial_accel_min = -9.0
	motes.radial_accel_max = -7.0
	motes.gravity = Vector3.ZERO
	motes.explosiveness = 0.6
	parent.add_child(motes)
	motes.global_position = at
	motes.emitting = true
	_free_after(motes, seconds + 0.1)
	var halo: MeshInstance3D = _soft_quad(Color(color, 0.0), 0.7, true)
	parent.add_child(halo)
	halo.global_position = at
	var swell: Tween = halo.create_tween()
	swell.tween_property(halo.material_override, "albedo_color:a", 0.8, seconds).set_ease(Tween.EASE_IN)
	swell.tween_callback(halo.queue_free)


## Sparks that drift up and fade slowly at `at`: embers after fire, glints after frost, motes of
## a blessing. `rise` is how fast they climb.
static func linger(parent: Node3D, at: Vector3, color: Color, amount: int, radius: float, rise: float = 0.5) -> void:
	var drift := sparks(color, amount, 1.0, 0.26)
	drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	drift.emission_sphere_radius = radius
	drift.explosiveness = 0.7
	drift.initial_velocity_min = 0.05
	drift.initial_velocity_max = 0.3
	drift.gravity = Vector3(0, rise, 0)
	drift.lifetime_randomness = 0.4
	parent.add_child(drift)
	drift.global_position = at
	drift.emitting = true
	_free_after(drift, drift.lifetime + 0.1)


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
	fall.tween_callback(floor_light.bind(parent, at, color, 0.8, seconds * 1.6))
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


## An unshaded, see-through material: effects glow without lights or post-processing.
static func glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.no_depth_test = false
	return material


## Glowing sparks: `particles`, drawn as additive soft dots that shrink as they fade.
static func sparks(color: Color, amount: int, lifetime: float, size: float) -> CPUParticles3D:
	if _spark_mesh == null:
		_spark_mesh = QuadMesh.new()
		var material: StandardMaterial3D = _soft_material(Color.WHITE, BaseMaterial3D.BILLBOARD_PARTICLES)
		material.vertex_color_use_as_albedo = true
		_spark_mesh.material = material
	var spray: CPUParticles3D = particles(color, amount, lifetime, size)
	spray.mesh = _spark_mesh
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.3))
	spray.scale_amount_curve = shrink
	return spray


## A soft dot `size` across: facing the camera (`billboard`), or lying flat on the floor.
static func _soft_quad(color: Color, size: float, billboard: bool) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	if not billboard:
		quad.orientation = PlaneMesh.FACE_Y
	var dot := MeshInstance3D.new()
	dot.mesh = quad
	dot.material_override = _soft_material(color,
		BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED)
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return dot


static func _soft_material(color: Color, billboard: BaseMaterial3D.BillboardMode) -> StandardMaterial3D:
	if _soft_dot == null:
		var falloff := Gradient.new()
		falloff.set_color(0, Color(1, 1, 1, 1))
		falloff.add_point(0.3, Color(1, 1, 1, 0.5))
		falloff.set_color(falloff.get_point_count() - 1, Color(1, 1, 1, 0))
		_soft_dot = GradientTexture2D.new()
		_soft_dot.gradient = falloff
		_soft_dot.fill = GradientTexture2D.FILL_RADIAL
		_soft_dot.fill_from = Vector2(0.5, 0.5)
		_soft_dot.fill_to = Vector2(1.0, 0.5)
		_soft_dot.width = 64
		_soft_dot.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_texture = _soft_dot
	material.albedo_color = color
	material.billboard_mode = billboard
	material.billboard_keep_scale = true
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
