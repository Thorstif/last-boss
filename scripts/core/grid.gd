class_name Grid
extends RefCounted
## All spatial rules for the square board, so 8-way movement is defined in one place.
## Pure and static: no nodes, no randomness, no mutation of its arguments.
##
## Units are passed in as sets of cells (Dictionary keyed by Vector2i, values ignored)
## rather than as unit objects, so this works before BattleState exists.

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]


## Steps between two cells with 8-way movement: the larger of the column and row gap.
static func distance(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = (a - b).abs()
	return maxi(d.x, d.y)


static func is_diagonal(dir: Vector2i) -> bool:
	return dir.x != 0 and dir.y != 0


## Whether a unit standing on `from` may step one tile in `dir`.
## 1. The target must not block movement (wall, pillar, out of bounds).
## 2. The target must not hold an enemy of the mover (`enemy_cells`).
## 3. A diagonal step cannot cut a corner: neither tile it squeezes between may block.
## Allies and units never block a diagonal.
static func can_step(
		board: BoardDef, from: Vector2i, dir: Vector2i, enemy_cells: Dictionary = {}) -> bool:
	var target: Vector2i = from + dir
	if board.blocks_move(target) or enemy_cells.has(target):
		return false
	if is_diagonal(dir):
		if board.blocks_move(Vector2i(from.x + dir.x, from.y)):
			return false
		if board.blocks_move(Vector2i(from.x, from.y + dir.y)):
			return false
	return true


## Breadth-first flood from `start`. Every step costs 1, so the first time a tile is
## reached is the cheapest. Tiles further than `budget` steps are not included.
## Ally tiles stay in the result so paths can pass through them; use `stoppable`
## to list where the unit may actually end its move.
static func flood(
		board: BoardDef, start: Vector2i, budget: int, enemy_cells: Dictionary = {}) -> FloodResult:
	var result := FloodResult.new()
	result.start = start
	result.cost[start] = 0
	var frontier: Array[Vector2i] = [start]
	var read: int = 0  # read index: pop_front() would shift the whole array each call
	while read < frontier.size():
		var cell: Vector2i = frontier[read]
		read += 1
		var steps: int = result.cost[cell]
		if steps >= budget:
			continue
		for dir: Vector2i in DIRS:
			var next: Vector2i = cell + dir
			if result.cost.has(next) or not can_step(board, cell, dir, enemy_cells):
				continue
			result.cost[next] = steps + 1
			result.came_from[next] = cell
			frontier.append(next)
	return result


## Tiles from the flood where the mover may stop: not its own tile, not an ally's.
static func stoppable(result: FloodResult, ally_cells: Dictionary = {}) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in result.cost:
		if cell != result.start and not ally_cells.has(cell):
			cells.append(cell)
	return cells


## The path from the flood's start to `target`, start excluded, target included.
## Empty if the target is the start or was not reached.
static func path_to(result: FloodResult, target: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if target == result.start or not result.cost.has(target):
		return path
	var cell: Vector2i = target
	while cell != result.start:
		path.append(cell)
		cell = result.came_from[cell]
	path.reverse()
	return path


## Whether `from` can see `to`: a straight line between the cell centres that no wall or pillar
## crosses. Units never block sight. Symmetric both ways round and in mirror image: where the
## line runs exactly along a pillar's edge, the two ways of stepping past it can disagree, and
## sight is clear if either way is.
## TODO(review): a line grazing a pillar's edge counts as clear (see DECISIONS_TO_REVIEW.md).
static func has_sight(board: BoardDef, from: Vector2i, to: Vector2i) -> bool:
	return _line_clear(board, from, to) or _line_clear(board, to, from)


## Steps from `start` to `finish` one cell at a time (Bresenham) and reports whether no cell in
## between blocks sight. Where the line passes exactly between two cells it picks one, and which
## one depends on the direction of the walk: `has_sight` walks both ways.
static func _line_clear(board: BoardDef, start: Vector2i, finish: Vector2i) -> bool:
	var dx: int = absi(finish.x - start.x)
	var dy: int = absi(finish.y - start.y)
	var step_x: int = 1 if start.x < finish.x else -1
	var step_y: int = 1 if start.y < finish.y else -1
	var error: int = dx - dy
	var cell: Vector2i = start
	while cell != finish:
		var doubled: int = error * 2
		if doubled > -dy:
			error -= dy
			cell.x += step_x
		if doubled < dx:
			error += dx
			cell.y += step_y
		if cell != finish and board.blocks_sight(cell):
			return false
	return true


## Every in-bounds cell within `radius` of `centre` (a square, since distance is 8-way).
static func square(board: BoardDef, centre: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(centre.y - radius, centre.y + radius + 1):
		for x: int in range(centre.x - radius, centre.x + radius + 1):
			if board.in_bounds(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	return cells
