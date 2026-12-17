class_name BoardView
extends Node3D
## Draws a BoardDef as a GridMap of KayKit dungeon pieces (art/kaykit, CC0) and owns the ONE
## conversion between grid cells and world space. Nothing else may do that maths. Pure view: it
## never changes the board, it only renders it. The walls are part of the board (the design's lair
## has them inside the 9 x 11 grid), so there is nothing drawn outside it: beyond the walls is the
## dark of the background.
##
## Board rows are drawn flipped: row 0 (the throne's end) is nearest the camera, so the boss sits
## at the bottom of the screen and the hero doors at the top. Only this file knows; every other
## script goes through cell_to_world / world_to_cell.
##
## Layer 0 (cell y = 0) holds floor tiles, with the top face at world y = 0.
## Layer 1 (cell y = 1) holds the tall pieces (walls, pillars) standing on that floor. A wall
## cell is only a KayKit wall face on its side toward the floor (the cell's orientation turns it),
## with a small post where two faces meet at a corner. The gateway (`BoardDef.doors`) is wall to
## the rules but drawn as an empty opening onto the dark, where the portcullis stands
## (LairDressing).
## TODO(review): which KayKit pieces and tints make the room is my call
## (DECISIONS_TO_REVIEW.md, "KayKit models").

enum Item {
	FLOOR_A, FLOOR_B, THRONE, WALL, PILLAR, CURB, FLOOR_A_WORN, FLOOR_B_WORN, CORNER, CORNER_LOW,
}
## How a highlight layer fills its tiles. Layers that mean danger differ by pattern as well as
## colour, so they stay apart for colour-blind players: wind-ups are striped, burning ground is
## dotted, a hero's threat range is outlined.
enum Pattern { SOLID, STRIPES, DOTS, OUTLINE }

const WALL_HEIGHT: float = 1.2
## Walls on the row nearest the camera are a low railing: a full wall there would project up
## the screen and hide the floor row behind it.
const CURB_HEIGHT: float = 0.25
## Pillars: big enough to read as cover (line of sight) at a glance, still under the walls.
const PILLAR_HEIGHT: float = 1.04
const PILLAR_WIDTH: float = 0.82
## How thick a wall's KayKit face is, at the side of its cell toward the floor.
const WALL_FACE: float = 0.25
const FLOOR_TILE: PackedScene = preload("res://art/kaykit/dungeon/floor_tile_small.gltf")
const FLOOR_WORN_A: PackedScene = preload("res://art/kaykit/dungeon/floor_tile_small_broken_A.gltf")
const FLOOR_WORN_B: PackedScene = preload("res://art/kaykit/dungeon/floor_tile_small_broken_B.gltf")
const WALL_PIECE: PackedScene = preload("res://art/kaykit/dungeon/wall.gltf")
const BARRIER_PIECE: PackedScene = preload("res://art/kaykit/dungeon/barrier.gltf")
const PILLAR_PIECE: PackedScene = preload("res://art/kaykit/dungeon/pillar.gltf")
## KayKit sizes: floor tiles are 2 x 2, walls 4 wide and 4 tall, barriers 4 wide and 1.1 tall,
## pillars 1.5 wide and 4 tall. Board cells are 1 x 1.
const KAYKIT_TILE: float = 2.0
const KAYKIT_WALL: float = 4.0
const KAYKIT_BARRIER_HEIGHT: float = 1.1
const KAYKIT_PILLAR: Vector2 = Vector2(1.5, 4.0)
## The KayKit floor's top face sits this high above its origin.
const KAYKIT_FLOOR_TOP: float = 0.05
## KayKit's stone is pale; the lair is darker and cooler. Alternate tiles are a shade apart so
## tiles are easy to count.
const FLOOR_A_TINT: Color = Color(0.6, 0.58, 0.68)
const FLOOR_B_TINT: Color = Color(0.5, 0.48, 0.58)
const THRONE_TINT: Color = Color(1.0, 0.78, 0.3)
const WALL_TINT: Color = Color(0.5, 0.5, 0.6)
const PILLAR_TINT: Color = Color(0.66, 0.64, 0.74)
## The corner posts, close to the colour of the walls' tops.
const WALL_TOP: Color = Color(0.2, 0.21, 0.27)
const HIGHLIGHT_SIZE: float = 0.92
const HIGHLIGHT_LIFT: float = 0.01
## Side of the generated pattern textures, in pixels.
const PATTERN_SIZE: int = 64

var _board: BoardDef
var _layers: Dictionary[StringName, MultiMeshInstance3D] = {}
## Layers that throb (danger that is about to go off), and the clock driving them.
var _pulsing: Array[StringName] = []
var _pulse_time: float = 0.0
## Torches and the door arch.
var _dressing: LairDressing
## The pillars and the low near wall, which fade while a unit stands behind them.
var _occluders: Occluders

@onready var _grid: GridMap = %Grid


func show_board(board: BoardDef) -> void:
	_board = board
	_grid.cell_size = Vector3.ONE
	_grid.cell_center_y = false
	_grid.mesh_library = _make_library()
	_grid.clear()
	if _occluders == null:
		_occluders = Occluders.new()
		_occluders.name = "Occluders"
		add_child(_occluders)
	_occluders.clear()
	for y: int in board.height:
		for x: int in board.width:
			var cell := Vector2i(x, y)
			if board.doors.has(cell):
				continue  # the gateway: an opening onto the dark
			if board.tile_at(cell) != BoardDef.Tile.WALL:  # no floor under walls
				_grid.set_cell_item(Vector3i(x, 0, _row(y)), _floor_item(board, cell))
			var tall: int = _tall_item(board, cell)
			var at := Vector3i(x, 1, _row(y))
			if tall in [Item.PILLAR, Item.CURB, Item.CORNER_LOW]:  # can hide a unit: fades (Occluders)
				var place := Transform3D(_grid.get_basis_with_orthogonal_index(_facing(board, cell)), _grid.map_to_local(at))
				_occluders.add(_grid.mesh_library.get_item_mesh(tall), _grid.transform * place, cell)
			elif tall >= 0:
				_grid.set_cell_item(at, tall, _facing(board, cell))
	if _dressing == null:
		_dressing = LairDressing.new()
		_dressing.name = "Dressing"
		add_child(_dressing)
	_dressing.dress(board, cell_to_world)


## The pillars and near-wall pieces that fade while a unit is behind them.
func occluders() -> Occluders:
	return _occluders


## How many torches light the room. For traces.
func torch_count() -> int:
	return _dressing.torch_count() if _dressing != null else 0


## Raises or drops the portcullis over the doors (LairDressing.set_gate); returns once done.
func set_gate(down: bool, seconds: float = 0.0) -> void:
	if _dressing != null:
		await _dressing.set_gate(down, seconds)


func gate_down() -> bool:
	return _dressing != null and _dressing.gate_down()


## Where the portcullis meets the floor, and how wide it is.
func gate_foot() -> Vector3:
	return _dressing.gate_foot() if _dressing != null else centre()


func gate_width() -> float:
	return _dressing.gate_width() if _dressing != null else 0.0


## Centre of a cell on the floor, in world space.
func cell_to_world(cell: Vector2i) -> Vector3:
	return _grid.to_global(_grid.map_to_local(Vector3i(cell.x, 0, _row(cell.y))))


## The cell under a world position. May be outside the board; check BoardDef.in_bounds.
func world_to_cell(world: Vector3) -> Vector2i:
	var map: Vector3i = _grid.local_to_map(_grid.to_local(world))
	return Vector2i(map.x, _row(map.z))


## Paints flat coloured quads on `cells`, replacing what that layer showed before. Each layer
## is one MultiMeshInstance3D however many cells it covers, and layers stack in the order
## they were first used. The colour's alpha sets how strong the tint is.
## `pattern` is fixed by the layer's first use.
func show_tiles(layer: StringName, cells: Array[Vector2i], color: Color, pattern: Pattern = Pattern.SOLID) -> void:
	var instance: MultiMeshInstance3D = _highlight_layer(layer, pattern)
	var multi: MultiMesh = instance.multimesh
	multi.instance_count = cells.size()
	for index: int in cells.size():
		var centre: Vector3 = cell_to_world(cells[index])
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(centre.x, 0.0, centre.z)))
		multi.set_instance_color(index, color)


## How many cells a layer is showing (0 for a layer never used). For traces.
func layer_cells(layer: StringName) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not _layers.has(layer):
		return cells
	var multi: MultiMesh = (_layers[layer] as MultiMeshInstance3D).multimesh
	for index: int in multi.instance_count:
		cells.append(world_to_cell(multi.get_instance_transform(index).origin))
	return cells


## Makes a layer's tiles throb gently (wind-ups about to go off), or stop.
func pulse(layer: StringName, on: bool) -> void:
	if on and not _pulsing.has(layer):
		_pulsing.append(layer)
	elif not on:
		_pulsing.erase(layer)
	set_process(not _pulsing.is_empty())


func _process(delta: float) -> void:
	_pulse_time += delta
	var strength: float = 0.7 + 0.3 * sin(_pulse_time * TAU * 1.2)
	for layer: StringName in _pulsing:
		if _layers.has(layer):
			var instance: MultiMeshInstance3D = _layers[layer]
			var material: StandardMaterial3D = instance.multimesh.mesh.surface_get_material(0)
			material.albedo_color = Color(1.0, 1.0, 1.0, strength)


func clear_tiles(layer: StringName) -> void:
	if _layers.has(layer):
		var instance: MultiMeshInstance3D = _layers[layer]
		instance.multimesh.instance_count = 0


## World position of the middle of the board.
func centre() -> Vector3:
	return _grid.to_global(Vector3(_board.width * 0.5, 0.0, _board.height * 0.5))


## Where the heroes come in: the middle of the doors (the board's middle if it has none).
func doors() -> Vector3:
	if _board == null or _board.doors.is_empty():
		return centre()
	var middle := Vector3.ZERO
	for door: Vector2i in _board.doors:
		middle += cell_to_world(door) / _board.doors.size()
	return middle


## The board in tiles.
func board_size() -> Vector2:
	return Vector2(_board.width, _board.height)


func _highlight_layer(layer: StringName, pattern: Pattern) -> MultiMeshInstance3D:
	if _layers.has(layer):
		return _layers[layer]
	var quad := PlaneMesh.new()
	quad.size = Vector2(HIGHLIGHT_SIZE, HIGHLIGHT_SIZE)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if pattern != Pattern.SOLID:
		material.albedo_texture = pattern_texture(pattern)
	quad.material = material
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = quad
	var instance := MultiMeshInstance3D.new()
	instance.name = "Highlight_%s" % layer
	instance.multimesh = multi
	# Floor tops are at y = 0; each layer sits a hair above the last so they never z-fight.
	instance.position.y = HIGHLIGHT_LIFT * (_layers.size() + 1)
	add_child(instance)
	_layers[layer] = instance
	return instance


func _floor_item(board: BoardDef, cell: Vector2i) -> int:
	if cell == board.throne:
		return Item.THRONE
	# Some slabs are a shade off, in a fixed scatter, so the floor is not a perfect checkerboard.
	var worn: bool = (cell.x * 7 + cell.y * 13) % 5 == 0
	if (cell.x + cell.y) % 2 == 0:
		return Item.FLOOR_A_WORN if worn else Item.FLOOR_A
	return Item.FLOOR_B_WORN if worn else Item.FLOOR_B


## The tall piece on a cell, or -1 for none. A wall with floor only diagonally beside it (a
## corner) is a post joining its two neighbours' faces; one with no floor near is nothing.
func _tall_item(board: BoardDef, cell: Vector2i) -> int:
	match board.tile_at(cell):
		BoardDef.Tile.WALL:
			var low: bool = _row(cell.y) == board.height - 1
			if _open_side(board, cell) == Vector2i.ZERO:
				if _open_corner(board, cell) == Vector2i.ZERO:
					return -1
				return Item.CORNER_LOW if low else Item.CORNER
			return Item.CURB if low else Item.WALL
		BoardDef.Tile.PILLAR:
			return Item.PILLAR
	return -1


## Which way a wall faces (a board step toward open floor), or ZERO for none. Faces toward the
## camera win, since the camera sees those; then the sides; then away.
func _open_side(board: BoardDef, cell: Vector2i) -> Vector2i:
	for step: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
		var next: Vector2i = cell + step
		if board.in_bounds(next) and board.tile_at(next) != BoardDef.Tile.WALL:
			return step
	return Vector2i.ZERO


## The diagonal step from a wall toward open floor, or ZERO for none.
func _open_corner(board: BoardDef, cell: Vector2i) -> Vector2i:
	for step: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var next: Vector2i = cell + step
		if board.in_bounds(next) and board.tile_at(next) != BoardDef.Tile.WALL:
			return step
	return Vector2i.ZERO


## The GridMap orientation that turns a wall piece (built facing +z) toward its open side, or a
## corner post (built toward +x +z) toward its open corner.
func _facing(board: BoardDef, cell: Vector2i) -> int:
	if board.tile_at(cell) != BoardDef.Tile.WALL:
		return 0
	var side: Vector2i = _open_side(board, cell)
	var turn: float = 0.0
	if side == Vector2i.ZERO:
		side = _open_corner(board, cell)
		turn = -PI * 0.25
	if side == Vector2i.ZERO:
		return 0
	# Board rows run the other way from GridMap rows, so a board step of +y is -z.
	var toward := Vector3(side.x, 0.0, -side.y)
	return _grid.get_orthogonal_index_from_basis(Basis(Vector3.UP, atan2(toward.x, toward.z) + turn))


func _make_library() -> MeshLibrary:
	var library := MeshLibrary.new()
	_add_floor(library, Item.FLOOR_A, "floor_a", FLOOR_TILE, FLOOR_A_TINT)
	_add_floor(library, Item.FLOOR_B, "floor_b", FLOOR_TILE, FLOOR_B_TINT)
	_add_floor(library, Item.FLOOR_A_WORN, "floor_a_worn", FLOOR_WORN_A, FLOOR_A_TINT)
	_add_floor(library, Item.FLOOR_B_WORN, "floor_b_worn", FLOOR_WORN_B, FLOOR_B_TINT)
	_add_floor(library, Item.THRONE, "throne", FLOOR_TILE, THRONE_TINT)
	# Cell y = 1 has its origin at world y = 1, so everything on layer 1 is dropped by 1.
	# KayKit's wall is 4 x 4 x 1, centred in depth: a slab WALL_FACE deep at the cell's open side.
	var face_at: float = 0.5 - WALL_FACE * 0.5
	_add_item(library, Item.WALL, "wall", merge([
		_piece(WALL_PIECE, Vector3(1.0 / KAYKIT_WALL, WALL_HEIGHT / KAYKIT_WALL, WALL_FACE),
			Vector3(0.0, -1.0, face_at), WALL_TINT),
	]))
	_add_item(library, Item.CURB, "curb", merge([
		_piece(BARRIER_PIECE, Vector3(1.0 / KAYKIT_WALL, CURB_HEIGHT / KAYKIT_BARRIER_HEIGHT, WALL_FACE * 2.0),
			Vector3(0.0, -1.0, face_at), WALL_TINT),
	]))
	for corner: Array in [[Item.CORNER, "corner", WALL_HEIGHT], [Item.CORNER_LOW, "corner_low", CURB_HEIGHT]]:
		var height: float = corner[2]
		_add_item(library, corner[0], corner[1], merge([
			[_box(Vector3(WALL_FACE, height, WALL_FACE)),
				Transform3D(Basis.IDENTITY, Vector3(face_at, height * 0.5 - 1.0, face_at)), _flat(WALL_TOP)],
		]))
	var pillar := Vector3(PILLAR_WIDTH / KAYKIT_PILLAR.x, PILLAR_HEIGHT / KAYKIT_PILLAR.y, PILLAR_WIDTH / KAYKIT_PILLAR.x)
	_add_item(library, Item.PILLAR, "pillar", merge([_piece(PILLAR_PIECE, pillar, Vector3(0.0, -1.0, 0.0), PILLAR_TINT)]))
	return library


## A floor tile filling its cell, top face at y = 0, tinted `tint`.
func _add_floor(library: MeshLibrary, id: int, item_name: String, scene: PackedScene, tint: Color) -> void:
	var size: float = 1.0 / KAYKIT_TILE
	_add_item(library, id, item_name, merge([
		_piece(scene, Vector3.ONE * size, Vector3(0.0, -KAYKIT_FLOOR_TOP * size, 0.0), tint),
	]))


## `[mesh, transform, material]` for the first mesh in a KayKit piece, scaled by `size` and
## moved by `offset`, its material tinted by `tint`.
func _piece(scene: PackedScene, size: Vector3, offset: Vector3, tint: Color) -> Array:
	var root: Node = scene.instantiate()
	var part: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = part.mesh
	var material := (mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	material.albedo_color = tint
	root.free()
	return [mesh, Transform3D(Basis.from_scale(size), offset), material]


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _add_item(library: MeshLibrary, id: int, item_name: String, mesh: Mesh) -> void:
	library.create_item(id)
	library.set_item_name(id, item_name)
	library.set_item_mesh(id, mesh)


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## One mesh from several pieces, each `[Mesh, Transform3D, Material]`: every surface of each
## piece, moved by its transform, drawn with its material.
static func merge(pieces: Array) -> ArrayMesh:
	var merged := ArrayMesh.new()
	for piece: Array in pieces:
		var mesh: Mesh = piece[0]
		var place: Transform3D = piece[1]
		var normal_basis: Basis = place.basis.inverse().transposed()
		for surface: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for index: int in vertices.size():
				vertices[index] = place * vertices[index]
			arrays[Mesh.ARRAY_VERTEX] = vertices
			if arrays[Mesh.ARRAY_NORMAL] != null:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for index: int in normals.size():
					normals[index] = (normal_basis * normals[index]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TANGENT] = null  # stale after scaling; the lair uses no normal maps
			merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			merged.surface_set_material(merged.get_surface_count() - 1, piece[2])
	return merged


## Board row <-> GridMap row. Its own inverse.
func _row(y: int) -> int:
	return _board.height - 1 - y



## A white texture whose alpha draws the pattern; the layer's colour tints it.
static func pattern_texture(pattern: Pattern) -> ImageTexture:
	var image := Image.create_empty(PATTERN_SIZE, PATTERN_SIZE, false, Image.FORMAT_RGBA8)
	var edge: int = 6
	for y: int in PATTERN_SIZE:
		for x: int in PATTERN_SIZE:
			var alpha: float = 1.0
			match pattern:
				Pattern.STRIPES:
					alpha = 1.0 if (x + y) % 16 < 8 else 0.3
				Pattern.DOTS:
					var local := Vector2(x % 16, y % 16) - Vector2(8, 8)
					alpha = 1.0 if local.length() < 4.5 else 0.3
				Pattern.OUTLINE:
					var border: bool = mini(mini(x, y), mini(PATTERN_SIZE - 1 - x, PATTERN_SIZE - 1 - y)) < edge
					alpha = 1.0 if border else 0.25
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)
