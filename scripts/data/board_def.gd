class_name BoardDef
extends Resource
## The board's single source of truth for the rules: size plus one tile type per cell.
## The 3D room is dressed by hand over it. Out-of-bounds cells count as walls, so
## callers never need a separate bounds check.

enum Tile { FLOOR, WALL, PILLAR }

@export var width: int = 9
@export var height: int = 11
## Where the boss starts (a floor tile), and the gateway in the wall the heroes come in through:
## wall tiles to the rules, where the portcullis stands.
@export var throne: Vector2i = Vector2i(4, 2)
@export var doors: Array[Vector2i] = [Vector2i(3, 10), Vector2i(4, 10), Vector2i(5, 10)]
## Row-major, width * height bytes, each a Tile value.
@export var tiles: PackedByteArray = PackedByteArray()


func _init(w: int = 9, h: int = 11) -> void:
	width = w
	height = h
	tiles.resize(w * h)  # zero-filled, which is Tile.FLOOR


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func tile_at(cell: Vector2i) -> Tile:
	if not in_bounds(cell):
		return Tile.WALL
	return tiles[cell.y * width + cell.x] as Tile


func set_tile(cell: Vector2i, tile: Tile) -> void:
	assert(in_bounds(cell), "set_tile out of bounds: %s" % cell)
	tiles[cell.y * width + cell.x] = tile


func blocks_move(cell: Vector2i) -> bool:
	return tile_at(cell) != Tile.FLOOR


func blocks_sight(cell: Vector2i) -> bool:
	return tile_at(cell) != Tile.FLOOR
