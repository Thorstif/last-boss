class_name StatusFx
extends Node3D
## What a unit's statuses and shield look like on the board: embers rising off a Burning unit,
## frost flakes round a Chilled one, stars circling a Stunned head, roots at a Rooted unit's
## feet, and a shimmering bubble while it has a shield (it flickers when the shield soaks a hit
## and shatters when it breaks). Taunt is drawn by the presenter as a tether between two units.

const EMBER: Color = Color(1.0, 0.55, 0.15)
const FROST: Color = Color(0.7, 0.92, 1.0)
const STAR: Color = Color(1.0, 0.9, 0.35)
const ROOT: Color = Color(0.45, 0.7, 0.3)
const BUBBLE: Color = Color(0.45, 0.85, 1.0, 0.22)
const STUN_HEIGHT: float = 1.15
const STAR_COUNT: int = 3
## The statuses that have a look here.
const SHOWN: Array[StringName] = [&"burning", &"chilled", &"stunned", &"rooted"]

var _effects: Dictionary[StringName, Node3D] = {}
var _shield: int = 0
var _bubble: MeshInstance3D
var _bubble_material: StandardMaterial3D
var _flicker: Tween
var _time: float = 0.0


func _init() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.62
	sphere.height = 1.24
	sphere.radial_segments = 16
	sphere.rings = 8
	_bubble_material = SpellFx.glow(BUBBLE)
	_bubble_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bubble = MeshInstance3D.new()
	_bubble.mesh = sphere
	_bubble.material_override = _bubble_material
	_bubble.position.y = 0.55
	_bubble.visible = false
	add_child(_bubble)
	set_process(false)  # only while stars spin or a bubble shimmers


## Shows `statuses` and `shield`. A shield that dropped flickers; one that broke shatters.
func show_state(statuses: Array[StringName], shield: int) -> void:
	for status: StringName in SHOWN:
		var wanted: bool = statuses.has(status)
		if wanted and not _effects.has(status):
			_effects[status] = _make(status)
			add_child(_effects[status])
		elif not wanted and _effects.has(status):
			_effects[status].queue_free()
			_effects.erase(status)
	_show_shield(shield)
	set_process(_effects.has(&"stunned") or _bubble.visible)


## The statuses drawn right now, plus "shield" while the bubble is up, for traces.
func shown() -> Array[String]:
	var names: Array[String] = []
	for status: StringName in _effects:
		names.append(String(status))
	if _bubble.visible:
		names.append("shield")
	return names


func _process(delta: float) -> void:
	_time += delta
	var stars: Node3D = _effects.get(&"stunned")
	if stars != null:
		stars.rotation.y = _time * 3.2
	if _bubble.visible and (_flicker == null or not _flicker.is_running()):
		_bubble_material.albedo_color.a = BUBBLE.a + 0.07 * sin(_time * 3.0)


func _show_shield(shield: int) -> void:
	var before: int = _shield
	_shield = shield
	if shield > 0 and before <= 0:
		_bubble.visible = true
		_bubble.scale = Vector3.ONE * 0.6
		var grow: Tween = create_tween()
		grow.tween_property(_bubble, "scale", Vector3.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	elif shield > 0 and shield < before:
		_flash_bubble()
	elif shield <= 0 and before > 0:
		_bubble.visible = false
		if is_inside_tree():
			SpellFx.burst(self, _bubble.position, BUBBLE.lerp(Color.WHITE, 0.3), 22, 2.4)


func _flash_bubble() -> void:
	if _flicker != null:
		_flicker.kill()
	_flicker = create_tween()
	for step: int in 3:
		_flicker.tween_property(_bubble_material, "albedo_color:a", 0.6, 0.04)
		_flicker.tween_property(_bubble_material, "albedo_color:a", 0.15, 0.06)
	_flicker.tween_property(_bubble_material, "albedo_color:a", BUBBLE.a, 0.1)


func _make(status: StringName) -> Node3D:
	match status:
		&"burning":
			return _drift(EMBER, Vector3(0, 1.6, 0), 14, 0.14)
		&"chilled":
			return _drift(FROST, Vector3(0, -0.5, 0), 9, 0.11)
		&"stunned":
			return _stars()
	return _roots()


## A steady stream of specks drifting off the body (embers rise, frost settles).
func _drift(color: Color, gravity: Vector3, amount: int, size: float) -> CPUParticles3D:
	var specks: CPUParticles3D = SpellFx.particles(color, amount, 0.9, size)
	specks.one_shot = false
	specks.explosiveness = 0.0
	specks.tree_entered.connect(func() -> void: specks.emitting = true)  # emitting needs the tree
	specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	specks.emission_box_extents = Vector3(0.28, 0.45, 0.28)
	specks.position.y = 0.55
	specks.spread = 25.0
	specks.initial_velocity_min = 0.1
	specks.initial_velocity_max = 0.35
	specks.gravity = gravity
	return specks


func _stars() -> Node3D:
	var ring := Node3D.new()
	ring.position.y = STUN_HEIGHT
	var material: StandardMaterial3D = SpellFx.glow(STAR)
	for index: int in STAR_COUNT:
		var star := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(0.22, 0.22, 0.06)
		star.mesh = mesh
		star.material_override = material
		var angle: float = TAU * index / STAR_COUNT
		star.position = Vector3(cos(angle), 0.0, sin(angle)) * 0.4
		ring.add_child(star)
	return ring


func _roots() -> Node3D:
	var roots := Node3D.new()
	var material: StandardMaterial3D = SpellFx.glow(ROOT)
	for index: int in 5:
		var root := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.06, 0.3, 0.06)
		root.mesh = mesh
		root.material_override = material
		var angle: float = TAU * index / 5.0
		root.position = Vector3(cos(angle) * 0.36, 0.12, sin(angle) * 0.36)
		root.rotation = Vector3(sin(angle) * 0.5, 0.0, -cos(angle) * 0.5)
		roots.add_child(root)
	return roots
