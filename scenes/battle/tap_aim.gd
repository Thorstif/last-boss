class_name TapAim
extends RefCounted
## Turns a tap on the screen into a board cell, with aim assist while a spell is armed.
##
## Figures stand about a tile tall, so on screen a hero's body covers the tile behind it, and a
## tap on the body would land on that tile. Tiles are also small on a phone. So while aiming, a
## tap goes to the nearest valid target within `REACH` tiles of it on screen, measuring to a
## unit's whole figure (feet to head), not just its tile. A tap well clear of every target
## still lands on its own tile.

## How far from a target (in tiles, as seen on screen) a tap still counts as aimed at it.
const REACH: float = 0.9
## Height of a target's figure (world units), feet to head.
const FIGURE_HEIGHT: float = 0.9


## The board cell under `screen` (window pixels), or null if the tap misses the floor or lands
## on a wall cell. A wall is drawn as a thin face on its floor side, so the rest of its cell looks
## like the dark outside the room: a tap there should do nothing, as one off the board does.
static func cell_at(camera: Camera3D, board_view: BoardView, board: BoardDef, screen: Vector2) -> Variant:
	var origin: Vector3 = camera.project_ray_origin(screen)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, camera.project_ray_normal(screen))
	if hit == null:
		return null
	var cell: Vector2i = board_view.world_to_cell(hit as Vector3)
	return cell if board.tile_at(cell) != BoardDef.Tile.WALL else null  # off the board is wall too


## The target in `targets` nearest the tap, if one is within `REACH` tiles on screen; otherwise
## `fallback` (the tile under the tap). `occupied`: which targets have a unit standing on them.
static func aim(
		camera: Camera3D, board_view: BoardView, screen: Vector2, targets: Array[Vector2i],
		occupied: Callable, fallback: Variant) -> Variant:
	if targets.is_empty():
		return fallback
	var tile: float = _tile_on_screen(camera, board_view, targets[0])
	var best: Variant = fallback
	var best_distance: float = REACH * tile
	for target: Vector2i in targets:
		var feet: Vector3 = board_view.cell_to_world(target)
		var top: Vector3 = feet + Vector3.UP * (FIGURE_HEIGHT if occupied.call(target) else 0.0)
		var distance: float = _to_segment(screen, camera.unproject_position(feet), camera.unproject_position(top))
		if distance < best_distance:
			best_distance = distance
			best = target
	return best


## How long a tile's side looks on screen (pixels), near `cell`.
static func _tile_on_screen(camera: Camera3D, board_view: BoardView, cell: Vector2i) -> float:
	var here: Vector2 = camera.unproject_position(board_view.cell_to_world(cell))
	var next: Vector2 = camera.unproject_position(board_view.cell_to_world(cell + Vector2i(1, 0)))
	return maxf(here.distance_to(next), 1.0)


static func _to_segment(point: Vector2, from: Vector2, to: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, from, to))
