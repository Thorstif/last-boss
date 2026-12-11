class_name Trophies
extends Node3D
## The lair keeps score: what each hero the boss killed this run dropped, left lying where they
## fell. Knights leave a sword and a dented shield, Rangers a snapped bow, Clerics a holy symbol.
## Kept small, flat and dull (no unit colours, nothing glowing, under every tile highlight's
## height but the floor's own) so the board still reads at a glance. Placement is fixed by
## the hero's name, so a pile looks the same after a reload.
## TODO(review): whether this clutters the board; see DECISIONS_TO_REVIEW.md. It is one commit
## on its own, easy to revert.

## At most this many items lie about; the oldest go first.
const MAX_ITEMS: int = 24
## How far an item may lie from its tile's centre.
const SCATTER: float = 0.2
## Items are modelled at this size and scaled up by it, so they show on a phone.
const ITEM_SCALE: float = 1.3
## Muted, so a trophy never reads as a unit: worn steel, old wood, tarnished brass. Light enough
## to stand out from the violet floor.
const STEEL: Color = Color(0.68, 0.7, 0.74)
const WOOD: Color = Color(0.5, 0.36, 0.24)
const BRASS: Color = Color(0.78, 0.64, 0.32)
const CLOTH: Color = Color(0.34, 0.3, 0.36)

var _materials: Dictionary[Color, StandardMaterial3D] = {}
## The heroes shown: {"name", "class", "tile"} each, for traces.
var _shown: Array[Dictionary] = []


## Lays out every fallen hero's leavings at `world_of(tile)`. Heroes without a tile are skipped.
func show_fallen(fallen: Array[Dictionary], world_of: Callable) -> void:
	for child: Node in get_children():
		child.queue_free()
	_shown.clear()
	var placed: Array[Dictionary] = fallen.filter(func(h: Dictionary) -> bool: return h.get("tile") is Array)
	for hero: Dictionary in placed.slice(maxi(0, placed.size() - MAX_ITEMS)):
		var tile: Array = hero["tile"]
		var spot: Vector3 = world_of.call(Vector2i(int(tile[0]), int(tile[1])))
		add_child(_item(str(hero.get("class", "")), str(hero.get("name", "")), spot))
		_shown.append({"name": hero.get("name", ""), "class": hero.get("class", ""), "tile": tile})


## What lies on the floor, oldest first, for traces.
func shown() -> Array[Dictionary]:
	return _shown


func _item(hero_class: String, hero_name: String, spot: Vector3) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(hero_name + hero_class)
	var item := Node3D.new()
	item.position = spot + Vector3(rng.randf_range(-SCATTER, SCATTER), 0.0, rng.randf_range(-SCATTER, SCATTER))
	item.rotation.y = rng.randf_range(0.0, TAU)
	item.scale = Vector3.ONE * ITEM_SCALE
	match hero_class:
		"knight":
			_part(item, Vector3(0.06, 0.025, 0.5), Vector3(0.0, 0.015, -0.05), STEEL)  # blade
			_part(item, Vector3(0.2, 0.03, 0.04), Vector3(0.0, 0.02, 0.21), STEEL)  # guard
			_part(item, Vector3(0.04, 0.035, 0.12), Vector3(0.0, 0.02, 0.29), WOOD)  # grip
			var shield := _disc(0.17, 0.03, CLOTH)
			shield.position = Vector3(0.24, 0.02, 0.08)
			shield.rotation.x = 0.12  # propped on its rim: dented, not lying neat
			item.add_child(shield)
		"ranger":
			# A bow snapped in two, and a spilled arrow.
			for half: float in [-1.0, 1.0]:
				var limb := Node3D.new()
				limb.rotation.y = 0.5 * half
				limb.position = Vector3(0.1 * half, 0.0, 0.0)
				_part(limb, Vector3(0.035, 0.03, 0.3), Vector3(0.0, 0.015, 0.0), WOOD)
				item.add_child(limb)
			_part(item, Vector3(0.02, 0.02, 0.4), Vector3(0.0, 0.01, 0.2), WOOD)
			_part(item, Vector3(0.06, 0.025, 0.05), Vector3(0.0, 0.015, 0.41), STEEL)
		"cleric":
			# A prayer book face down, and the holy symbol on its chain.
			_part(item, Vector3(0.22, 0.05, 0.28), Vector3(0.0, 0.025, 0.0), CLOTH)
			var symbol := _disc(0.08, 0.025, BRASS)
			symbol.position = Vector3(0.2, 0.012, 0.14)
			item.add_child(symbol)
			_part(item, Vector3(0.015, 0.015, 0.16), Vector3(0.14, 0.008, 0.06), BRASS)
		_:
			_part(item, Vector3(0.2, 0.04, 0.2), Vector3(0.0, 0.02, 0.0), CLOTH)
	return item


func _part(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = _material(color)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func _disc(radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	var disc := MeshInstance3D.new()
	disc.mesh = mesh
	disc.material_override = _material(color)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return disc


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		_materials[color] = material
	return _materials[color]
