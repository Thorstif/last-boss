class_name Figure
extends Node3D
## A unit's stand-in model until real art arrives: a tabletop miniature built from primitive
## shapes on a round base, one silhouette per class, in the unit's team colour so it still
## matches its chip on the turn strip. The origin is at the feet; every figure faces the camera
## (+z), like miniatures turned toward the player.
##
## The parts keep their own colours. `paint` recolours them all at once (a status tint, a white
## flash, a fade), and `warn` makes them all glow red (low health). Glowing parts (the Archmage's
## orb, the Cleric's halo) keep their glow through both.
## TODO(review): the stand-in look is my call (DECISIONS_TO_REVIEW.md, "Stand-in art").

const STEEL: Color = Color(0.72, 0.74, 0.8)
const SKIN: Color = Color(0.93, 0.76, 0.62)
const WOOD: Color = Color(0.45, 0.3, 0.18)
const GOLD: Color = Color(0.95, 0.76, 0.3)
const CLOTH_WHITE: Color = Color(0.94, 0.92, 0.86)
const BASE_RADIUS: float = 0.3
const BASE_HEIGHT: float = 0.05

## How tall the figure stands, for placing the health bar above it (heroes 1, the boss more).
var top: float = 1.0

var _materials: Array[StandardMaterial3D] = []
var _bases: Array[Color] = []
var _glowing: Array[bool] = []


## Builds the figure for a unit kind (`UnitDef.id`). An unknown kind gets a plain robed figure.
static func build(kind: StringName, color: Color) -> Figure:
	var figure := Figure.new()
	figure.name = "Figure"
	figure._add_base(color)
	match kind:
		&"knight":
			figure._knight(color)
		&"ranger":
			figure._ranger(color)
		&"cleric":
			figure._cleric(color)
		&"archmage":
			figure._archmage(color)
		_:
			figure._robe(color, 0.14, 0.28, 0.62)
			figure._sphere(SKIN, 0.12, Vector3(0.0, 0.78, 0.02))
	return figure


## Recolours every part: toward `tint` by `amount` (Chilled), then toward white by `flash`
## (a hit), at opacity `alpha` (a death fade; switch `transparent` on first).
func paint(tint: Color, amount: float, flash: float, alpha: float) -> void:
	for index: int in _materials.size():
		var colour: Color = _bases[index].lerp(tint, amount).lerp(Color.WHITE, flash)
		colour.a = alpha
		_materials[index].albedo_color = colour


func set_transparent(on: bool) -> void:
	for material: StandardMaterial3D in _materials:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if on else BaseMaterial3D.TRANSPARENCY_DISABLED


## Red glow over every part that does not already glow, at `energy` (0 for none).
func warn(energy: float) -> void:
	for index: int in _materials.size():
		if _glowing[index]:
			continue
		var material: StandardMaterial3D = _materials[index]
		material.emission_enabled = energy > 0.0
		material.emission = UnitBody.LOW_COLOR
		material.emission_energy_multiplier = energy


## How many parts the figure has. For tests.
func part_count() -> int:
	return _materials.size()


func _knight(color: Color) -> void:
	_robe(color, 0.2, 0.24, 0.5)
	_sphere(STEEL, 0.1, Vector3(-0.2, 0.55, 0.0))
	_sphere(STEEL, 0.1, Vector3(0.2, 0.55, 0.0))
	_sphere(STEEL, 0.15, Vector3(0.0, 0.73, 0.0))
	_box(color.darkened(0.6), Vector3(0.2, 0.035, 0.05), Vector3(0.0, 0.73, 0.13))
	_box(color.lightened(0.2), Vector3(0.045, 0.1, 0.24), Vector3(0.0, 0.89, -0.02))
	# Sword at the right hand, shield on the left arm, turned a little toward the middle.
	_box(STEEL.lightened(0.2), Vector3(0.05, 0.46, 0.025), Vector3(0.27, 0.48, 0.1))
	_box(GOLD, Vector3(0.16, 0.035, 0.05), Vector3(0.27, 0.25, 0.1))
	_box(STEEL, Vector3(0.34, 0.42, 0.06), Vector3(-0.2, 0.4, 0.2), Vector3(0.0, 18.0, 0.0))
	_box(color, Vector3(0.22, 0.28, 0.02), Vector3(-0.19, 0.4, 0.235), Vector3(0.0, 18.0, 0.0))


func _ranger(color: Color) -> void:
	_robe(color, 0.12, 0.26, 0.6)
	_sphere(SKIN, 0.11, Vector3(0.0, 0.73, 0.03))
	var hood: Color = color.darkened(0.3)
	_sphere(hood, 0.145, Vector3(0.0, 0.76, -0.03))
	_cone(hood, 0.09, 0.18, Vector3(0.0, 0.88, -0.1), Vector3(-35.0, 0.0, 0.0))
	# Quiver on the back with fletchings showing, bow in the left hand.
	_cylinder(WOOD, 0.06, 0.36, Vector3(-0.12, 0.6, -0.17), Vector3(-20.0, 0.0, 18.0))
	_box(CLOTH_WHITE, Vector3(0.12, 0.06, 0.04), Vector3(-0.18, 0.8, -0.22), Vector3(-20.0, 0.0, 18.0))
	_cylinder(WOOD, 0.025, 0.42, Vector3(-0.3, 0.64, 0.08), Vector3(0.0, 0.0, -14.0))
	_cylinder(WOOD, 0.025, 0.42, Vector3(-0.3, 0.27, 0.08), Vector3(0.0, 0.0, 14.0))
	_box(CLOTH_WHITE, Vector3(0.012, 0.74, 0.012), Vector3(-0.24, 0.46, 0.08))


func _cleric(color: Color) -> void:
	_robe(color, 0.14, 0.28, 0.62)
	_ring(CLOTH_WHITE, 0.18, 0.23, Vector3(0.0, 0.42, 0.0))
	_sphere(SKIN, 0.12, Vector3(0.0, 0.79, 0.02))
	_sphere(CLOTH_WHITE, 0.13, Vector3(0.0, 0.81, -0.04))
	_ring(GOLD, 0.12, 0.16, Vector3(0.0, 1.0, 0.0), true)
	# Staff topped with a sun disc turned to face the camera.
	_cylinder(WOOD, 0.025, 0.86, Vector3(0.27, 0.46, 0.05))
	_cylinder(GOLD, 0.1, 0.03, Vector3(0.27, 0.93, 0.05), Vector3(90.0, 0.0, 0.0), true)


func _archmage(color: Color) -> void:
	top = 1.2
	_robe(color, 0.13, 0.32, 0.7)
	_ring(GOLD, 0.29, 0.34, Vector3(0.0, 0.08, 0.0))
	_sphere(color, 0.13, Vector3(-0.16, 0.66, 0.0))
	_sphere(color, 0.13, Vector3(0.16, 0.66, 0.0))
	_sphere(SKIN, 0.12, Vector3(0.0, 0.84, 0.02))
	_cone(CLOTH_WHITE, 0.0, 0.22, Vector3(0.0, 0.72, 0.09), Vector3(180.0, 0.0, 0.0), 0.1)
	var hat: Color = color.darkened(0.35)
	_cylinder(hat, 0.26, 0.03, Vector3(0.0, 0.93, 0.0))
	_ring(GOLD, 0.13, 0.17, Vector3(0.0, 0.96, 0.0))
	_cone(hat, 0.0, 0.32, Vector3(0.0, 1.1, -0.03), Vector3(-14.0, 0.0, 0.0), 0.15)
	# Staff with a glowing orb, held out to the right.
	_cylinder(WOOD, 0.03, 1.0, Vector3(0.33, 0.52, 0.06))
	_sphere(Color(0.85, 0.7, 1.0), 0.09, Vector3(0.33, 1.08, 0.06), true)


func _add_base(color: Color) -> void:
	_cylinder(color.darkened(0.55), BASE_RADIUS, BASE_HEIGHT, Vector3(0.0, BASE_HEIGHT * 0.5, 0.0))
	_ring(color.darkened(0.1), BASE_RADIUS - 0.03, BASE_RADIUS + 0.005, Vector3(0.0, BASE_HEIGHT, 0.0))


## A body widening toward the floor, standing on the base.
func _robe(color: Color, top: float, bottom: float, height: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 16
	_part(mesh, color, Vector3(0.0, BASE_HEIGHT + height * 0.5, 0.0))


func _sphere(color: Color, radius: float, at: Vector3, glow: bool = false) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 7
	_part(mesh, color, at, Vector3.ZERO, glow)


func _box(color: Color, size: Vector3, at: Vector3, degrees: Vector3 = Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(mesh, color, at, degrees)


func _cylinder(
		color: Color, radius: float, height: float, at: Vector3,
		degrees: Vector3 = Vector3.ZERO, glow: bool = false) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	_part(mesh, color, at, degrees, glow)


## A cone pointing up (turn it over with `degrees`), `bottom` wide.
func _cone(color: Color, top: float, height: float, at: Vector3, degrees: Vector3, bottom: float = 0.0) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom if bottom > 0.0 else 0.09
	mesh.height = height
	mesh.radial_segments = 12
	_part(mesh, color, at, degrees)


## A flat ring lying on the floor plane (a belt, a hat band, a halo).
func _ring(color: Color, inner: float, outer: float, at: Vector3, glow: bool = false) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 6
	_part(mesh, color, at, Vector3.ZERO, glow)


func _part(mesh: PrimitiveMesh, color: Color, at: Vector3, degrees: Vector3 = Vector3.ZERO, glow: bool = false) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	if glow:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.4
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.rotation_degrees = degrees
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	_materials.append(material)
	_bases.append(color)
	_glowing.append(glow)
