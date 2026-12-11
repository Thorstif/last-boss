class_name BoardView
extends Node3D
## Draws a BoardDef as a GridMap of stand-in stone pieces and owns the ONE conversion between
## grid cells and world space. Nothing else may do that maths. Pure view: it never changes
## the board, it only renders it. The walls are part of the board (the design's lair has
## them inside the 9 x 11 grid), so there is nothing drawn outside it.
##
## Board rows are drawn flipped: row 0 (the throne's end) is nearest the camera, so the boss sits
## at the bottom of the screen and the hero doors at the top. Only this file knows; every other
## script goes through cell_to_world / world_to_cell.
##
## Layer 0 (cell y = 0) holds floor slabs, with the top face at world y = 0.
## Layer 1 (cell y = 1) holds the tall pieces (walls, pillars) standing on that floor.

enum Item { FLOOR_A, FLOOR_B, THRONE, DOOR, WALL, PILLAR, CURB, FLOOR_A_WORN, FLOOR_B_WORN }
## How a highlight layer fills its tiles. Layers that mean danger differ by pattern as well as
## colour, so they stay apart for colour-blind players: wind-ups are striped, burning ground is
## dotted, a hero's threat range is outlined.
enum Pattern { SOLID, STRIPES, DOTS, OUTLINE }

const WALL_HEIGHT: float = 1.2
## Walls on the row nearest the camera are low curbs: a full wall there would project up
## the screen and hide the floor row behind it.
const CURB_HEIGHT: float = 0.25
const PILLAR_HEIGHT: float = 0.8
const PILLAR_WIDTH: float = 0.7
## Thin, over a dark bed, so the gaps between slabs show in both directions from the tilted camera.
const SLAB_HEIGHT: float = 0.04
const BED_DEPTH: float = 0.08
const BED_COLOR: Color = Color(0.08, 0.075, 0.1)
## Floor slabs are a little smaller than their cell: the dark gaps read as grout and make
## tiles easy to count.
const SLAB_SIZE: float = 0.94
## The lighter band on top of walls and curbs, so their edges stand out from the floor.
const CAP_HEIGHT: float = 0.07
const STONE: Color = Color(0.62, 0.55, 0.48)
const WALL_COLOR: Color = Color(0.13, 0.13, 0.17)
const WALL_CAP: Color = Color(0.21, 0.2, 0.26)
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

@onready var _grid: GridMap = %Grid


func show_board(board: BoardDef) -> void:
	_board = board
	_grid.cell_size = Vector3.ONE
	_grid.cell_center_y = false
	_grid.mesh_library = _make_library()
	_grid.clear()
	for y: int in board.height:
		for x: int in board.width:
			var cell := Vector2i(x, y)
			if board.tile_at(cell) != BoardDef.Tile.WALL:  # no floor under walls
				_grid.set_cell_item(Vector3i(x, 0, _row(y)), _floor_item(board, cell))
			var tall: int = _tall_item(board, cell)
			if tall >= 0:
				_grid.set_cell_item(Vector3i(x, 1, _row(y)), tall)
	if _dressing == null:
		_dressing = LairDressing.new()
		_dressing.name = "Dressing"
		add_child(_dressing)
	_dressing.dress(board, cell_to_world)


## How many torches light the room. For traces.
func torch_count() -> int:
	return _dressing.torch_count() if _dressing != null else 0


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
	if board.doors.has(cell):
		return Item.DOOR
	# Some slabs are a shade off, in a fixed scatter, so the floor is not a perfect checkerboard.
	var worn: bool = (cell.x * 7 + cell.y * 13) % 5 == 0
	if (cell.x + cell.y) % 2 == 0:
		return Item.FLOOR_A_WORN if worn else Item.FLOOR_A
	return Item.FLOOR_B_WORN if worn else Item.FLOOR_B


## The tall piece on a cell, or -1 for none.
func _tall_item(board: BoardDef, cell: Vector2i) -> int:
	match board.tile_at(cell):
		BoardDef.Tile.WALL:
			return Item.CURB if _row(cell.y) == board.height - 1 else Item.WALL
		BoardDef.Tile.PILLAR:
			return Item.PILLAR
	return -1


func _make_library() -> MeshLibrary:
	var library := MeshLibrary.new()
	_add_slab(library, Item.FLOOR_A, "floor_a", Color(0.36, 0.34, 0.40))
	_add_slab(library, Item.FLOOR_B, "floor_b", Color(0.30, 0.28, 0.34))
	_add_slab(library, Item.FLOOR_A_WORN, "floor_a_worn", Color(0.39, 0.36, 0.41))
	_add_slab(library, Item.FLOOR_B_WORN, "floor_b_worn", Color(0.27, 0.26, 0.32))
	_add_slab(library, Item.THRONE, "throne", Color(0.85, 0.68, 0.20))
	_add_slab(library, Item.DOOR, "door", Color(0.50, 0.30, 0.16))
	_add_capped(library, Item.WALL, "wall", WALL_HEIGHT)
	_add_capped(library, Item.CURB, "curb", CURB_HEIGHT)
	_add_pillar(library)
	return library


func _add_slab(library: MeshLibrary, id: int, item_name: String, color: Color) -> void:
	# Cell y = 0 has its origin at world y = 0, so lower the slab until its top face is at 0.
	var mesh: ArrayMesh = stack([
		[_box(Vector3(SLAB_SIZE, SLAB_HEIGHT, SLAB_SIZE)), Vector3(0.0, -SLAB_HEIGHT * 0.5, 0.0), color],
		[_box(Vector3(1.0, BED_DEPTH, 1.0)), Vector3(0.0, -SLAB_HEIGHT - BED_DEPTH * 0.5, 0.0), BED_COLOR],
	])
	_add_item(library, id, item_name, mesh)


## A wall block with a lighter cap. Cell y = 1 has its origin at world y = 1, so everything on
## layer 1 is dropped by 1 to stand on the floor.
func _add_capped(library: MeshLibrary, id: int, item_name: String, height: float) -> void:
	var body: float = height - CAP_HEIGHT
	var mesh: ArrayMesh = stack([
		[_box(Vector3(1.0, body, 1.0)), Vector3(0.0, body * 0.5 - 1.0, 0.0), WALL_COLOR],
		[_box(Vector3(1.0, CAP_HEIGHT, 1.0)), Vector3(0.0, height - CAP_HEIGHT * 0.5 - 1.0, 0.0), WALL_CAP],
	])
	_add_item(library, id, item_name, mesh)


## A stone column: square plinth, round shaft, a round cap, PILLAR_HEIGHT tall in all.
func _add_pillar(library: MeshLibrary) -> void:
	var plinth: float = 0.14
	var cap: float = 0.08
	var shaft_height: float = PILLAR_HEIGHT - plinth - cap
	var shaft := CylinderMesh.new()
	shaft.top_radius = PILLAR_WIDTH * 0.36
	shaft.bottom_radius = PILLAR_WIDTH * 0.4
	shaft.height = shaft_height
	shaft.radial_segments = 16
	var top := CylinderMesh.new()
	top.top_radius = PILLAR_WIDTH * 0.43
	top.bottom_radius = PILLAR_WIDTH * 0.43
	top.height = cap
	top.radial_segments = 16
	var mesh: ArrayMesh = stack([
		[_box(Vector3(PILLAR_WIDTH, plinth, PILLAR_WIDTH)), Vector3(0.0, plinth * 0.5 - 1.0, 0.0), STONE.darkened(0.2)],
		[shaft, Vector3(0.0, plinth + shaft_height * 0.5 - 1.0, 0.0), STONE],
		[top, Vector3(0.0, PILLAR_HEIGHT - cap * 0.5 - 1.0, 0.0), STONE.lightened(0.12)],
	])
	_add_item(library, Item.PILLAR, "pillar", mesh)


func _add_item(library: MeshLibrary, id: int, item_name: String, mesh: Mesh) -> void:
	library.create_item(id)
	library.set_item_name(id, item_name)
	library.set_item_mesh(id, mesh)


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## One mesh from several primitive pieces, each `[PrimitiveMesh, offset: Vector3, colour]`,
## one surface (and material) per piece.
static func stack(pieces: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for piece: Array in pieces:
		var arrays: Array = (piece[0] as PrimitiveMesh).get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var offset: Vector3 = piece[1]
		for index: int in vertices.size():
			vertices[index] += offset
		arrays[Mesh.ARRAY_VERTEX] = vertices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := StandardMaterial3D.new()
		material.albedo_color = piece[2]
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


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
