class_name Occluders
extends Node3D
## The parts of the room that can stand between the camera and a unit: the pillars. (The walls
## cannot: the side and far walls are never in front of the floor, and the low wall at the
## throne end sits below the units' feet.) Each is its own mesh with its own materials (the rest
## of the room is one GridMap, whose pieces share theirs), so each can fade to see-through while
## a unit stands behind it, and back once nobody does. A faded pillar still shows, so it still
## reads as cover.

## UnitViews put themselves in this group; those are the units looked for behind the pieces.
const UNITS: StringName = &"board_units"
const FADED_ALPHA: float = 0.4
## Frames every piece is drawn see-through by `warm`.
const WARM_FRAMES: int = 3
const FADE_SECONDS: float = 0.18
## A unit counts as hidden when at least this share of its screen box is behind a piece.
const HIDDEN_SHARE: float = 0.12
## A unit's box, from its feet: this tall and wide (world units).
const UNIT_HEIGHT: float = 1.15
const UNIT_WIDTH: float = 0.6


class Piece:
	extends RefCounted
	var cell: Vector2i
	var node: MeshInstance3D
	var materials: Array[StandardMaterial3D] = []
	var alpha: float = 1.0


var _pieces: Array[Piece] = []
var _warm_frames: int = 0


## Takes every piece away (a new board).
func clear() -> void:
	for piece: Piece in _pieces:
		piece.node.queue_free()
	_pieces.clear()


## A piece standing on board `cell`: `mesh` placed at `place` (in this node's space).
func add(mesh: Mesh, place: Transform3D, cell: Vector2i) -> void:
	var piece := Piece.new()
	piece.cell = cell
	piece.node = MeshInstance3D.new()
	piece.node.name = "Piece_%d_%d" % [cell.x, cell.y]
	piece.node.mesh = mesh
	piece.node.transform = place
	for surface: int in mesh.get_surface_count():
		var material := (mesh.surface_get_material(surface) as StandardMaterial3D).duplicate() as StandardMaterial3D
		piece.node.set_surface_override_material(surface, material)
		piece.materials.append(material)
	add_child(piece.node)
	_pieces.append(piece)


## The cells whose piece is faded, or fading out, now. For traces and tests.
func faded() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for piece: Piece in _pieces:
		if piece.alpha < 1.0:
			cells.append(piece.cell)
	return cells


## Behind the title (BattleWarmup): every piece drawn just short of opaque for a few frames, so
## its see-through shader is ready before a unit first steps behind it.
func warm() -> void:
	_warm_frames = WARM_FRAMES
	for piece: Piece in _pieces:
		_set_alpha(piece, 0.99)


## How many pieces there are. For tests.
func count() -> int:
	return _pieces.size()


func _process(delta: float) -> void:
	if _warm_frames > 0:
		_warm_frames -= 1
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _pieces.is_empty():
		return
	var units: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(UNITS):
		var unit := node as Node3D
		if unit != null and unit.is_visible_in_tree():
			units.append(unit)
	for piece: Piece in _pieces:
		var hiding: bool = piece.node.is_visible_in_tree() and _hides_any(camera, piece.node, units)
		var target: float = FADED_ALPHA if hiding else 1.0
		var step: float = (1.0 - FADED_ALPHA) * delta / FADE_SECONDS
		var alpha: float = move_toward(piece.alpha, target, step)
		if not is_equal_approx(alpha, piece.alpha):
			_set_alpha(piece, alpha)


## Whether `node` covers a good part of any of `units` standing behind it, as `camera` sees it.
func _hides_any(camera: Camera3D, node: MeshInstance3D, units: Array[Node3D]) -> bool:
	var box: AABB = node.global_transform * node.get_aabb()
	var cover := Rect2(camera.unproject_position(box.position), Vector2.ZERO)
	for corner: int in 8:
		cover = cover.expand(camera.unproject_position(box.get_endpoint(corner)))
	var forward: Vector3 = -camera.global_basis.z
	var depth: float = (box.get_center() - camera.global_position).dot(forward)
	var side: Vector3 = camera.global_basis.x * UNIT_WIDTH * 0.5
	for unit: Node3D in units:
		var feet: Vector3 = unit.global_position
		if (feet - camera.global_position).dot(forward) <= depth:
			continue  # in front of the piece, not behind it
		var head: Vector3 = feet + Vector3.UP * UNIT_HEIGHT
		var body := Rect2(camera.unproject_position(feet - side), Vector2.ZERO)
		for point: Vector3 in [feet + side, head - side, head + side]:
			body = body.expand(camera.unproject_position(point))
		var area: float = body.get_area()
		if area > 0.0 and body.intersection(cover).get_area() >= area * HIDDEN_SHARE:
			return true
	return false


func _set_alpha(piece: Piece, alpha: float) -> void:
	piece.alpha = alpha
	var see_through: bool = alpha < 1.0
	for material: StandardMaterial3D in piece.materials:
		material.albedo_color.a = alpha
		# Opaque when whole, so it casts its shadow and skips the transparent pass; the depth
		# pre-pass keeps a faded piece's own faces from showing through each other.
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if see_through \
			else BaseMaterial3D.TRANSPARENCY_DISABLED
