extends GutTest
## Grid: flood fill, stoppable tiles and paths.

const CENTRE := Vector2i(2, 2)


func _open(w: int = 5, h: int = 5) -> BoardDef:
	return BoardDef.new(w, h)


func _cells(list: Array[Vector2i]) -> Dictionary:
	var cell_set: Dictionary = {}
	for cell: Vector2i in list:
		cell_set[cell] = true
	return cell_set


# --- flood ----------------------------------------------------------------


func test_flood_with_zero_budget_reaches_only_the_start() -> void:
	var result := Grid.flood(_open(), CENTRE, 0)
	assert_eq(result.cost.size(), 1)
	assert_eq(result.cost[CENTRE], 0)


func test_flood_on_open_floor_is_a_square() -> void:
	var result := Grid.flood(_open(9, 9), Vector2i(4, 4), 2)
	assert_eq(result.cost.size(), 25)  # (2r + 1)^2
	assert_eq(result.cost[Vector2i(6, 6)], 2, "diagonal costs the same as straight")
	assert_eq(result.cost[Vector2i(4, 6)], 2)
	assert_false(result.can_reach(Vector2i(7, 4)))


func test_flood_cost_equals_grid_distance_without_obstacles() -> void:
	var result := Grid.flood(_open(9, 9), Vector2i(0, 0), 20)
	for cell: Vector2i in result.cost:
		assert_eq(result.cost[cell], Grid.distance(Vector2i(0, 0), cell), "cell %s" % cell)


func test_flood_is_clipped_to_the_board() -> void:
	var result := Grid.flood(_open(3, 3), Vector2i(0, 0), 10)
	assert_eq(result.cost.size(), 9)


func test_flood_does_not_enter_walls_or_pillars() -> void:
	var board := _open()
	board.set_tile(Vector2i(3, 2), BoardDef.Tile.WALL)
	board.set_tile(Vector2i(1, 2), BoardDef.Tile.PILLAR)
	var result := Grid.flood(board, CENTRE, 4)
	assert_false(result.can_reach(Vector2i(3, 2)))
	assert_false(result.can_reach(Vector2i(1, 2)))


func test_flood_routes_around_a_wall_through_the_gap() -> void:
	# Wall down column 2 with a gap at row 4. Start left of it, target right of it.
	var board := _open(5, 5)
	for y: int in 4:
		board.set_tile(Vector2i(2, y), BoardDef.Tile.WALL)
	var result := Grid.flood(board, Vector2i(0, 0), 20)
	assert_true(result.can_reach(Vector2i(4, 0)))
	assert_gt(result.cost[Vector2i(4, 0)], Grid.distance(Vector2i(0, 0), Vector2i(4, 0)))
	var path := Grid.path_to(result, Vector2i(4, 0))
	assert_true(path.has(Vector2i(2, 4)), "must pass through the only gap")


func test_flood_cannot_reach_a_sealed_off_area() -> void:
	var board := _open(5, 5)
	for y: int in 5:
		board.set_tile(Vector2i(2, y), BoardDef.Tile.WALL)
	var result := Grid.flood(board, Vector2i(0, 0), 20)
	assert_false(result.can_reach(Vector2i(4, 4)))
	assert_eq(result.cost.size(), 10)  # columns 0 and 1 only


func test_flood_does_not_squeeze_through_a_diagonal_wall_gap() -> void:
	# A wall ring splits the 4x4 board in two. The halves touch only at the diagonal
	# between (1,1) and (2,2), which is pinched shut by walls at (1,2) and (2,1).
	var board := _open(4, 4)
	var walls: Array[Vector2i] = [
		Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 2), Vector2i(2, 0),
		Vector2i(0, 3), Vector2i(3, 0), Vector2i(1, 3), Vector2i(3, 1),
	]
	for wall: Vector2i in walls:
		board.set_tile(wall, BoardDef.Tile.WALL)
	var result := Grid.flood(board, Vector2i(1, 1), 10)
	assert_false(result.can_reach(Vector2i(2, 2)))
	assert_true(result.can_reach(Vector2i(0, 0)))


func test_enemies_block_the_flood_but_allies_do_not() -> void:
	# A one-wide corridor along row 0: an enemy seals it, an ally does not.
	var board := _open(5, 1)
	var sealed := Grid.flood(board, Vector2i(0, 0), 10, _cells([Vector2i(2, 0)]))
	assert_false(sealed.can_reach(Vector2i(2, 0)))
	assert_false(sealed.can_reach(Vector2i(4, 0)))
	var open := Grid.flood(board, Vector2i(0, 0), 10)  # allies are simply not passed in
	assert_true(open.can_reach(Vector2i(4, 0)))


func test_flood_does_not_mutate_its_inputs() -> void:
	var board := _open()
	board.set_tile(Vector2i(3, 2), BoardDef.Tile.WALL)
	var tiles_before := board.tiles.duplicate()
	var enemies := _cells([Vector2i(0, 0)])
	Grid.flood(board, CENTRE, 5, enemies)
	assert_eq(board.tiles, tiles_before)
	assert_eq(enemies.size(), 1)


# --- stoppable ------------------------------------------------------------


func test_stoppable_excludes_start_and_ally_tiles() -> void:
	var result := Grid.flood(_open(3, 1), Vector2i(0, 0), 5)
	var stops := Grid.stoppable(result, _cells([Vector2i(1, 0)]))
	assert_false(stops.has(Vector2i(0, 0)))
	assert_false(stops.has(Vector2i(1, 0)))
	assert_true(stops.has(Vector2i(2, 0)))
	assert_eq(stops.size(), 1)


func test_paths_pass_through_allies_even_though_they_cannot_stop_there() -> void:
	var result := Grid.flood(_open(3, 1), Vector2i(0, 0), 5)
	assert_eq(Grid.path_to(result, Vector2i(2, 0)), [Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])


# --- path_to --------------------------------------------------------------


func test_path_excludes_start_and_includes_target() -> void:
	var result := Grid.flood(_open(), Vector2i(0, 0), 10)
	var path := Grid.path_to(result, Vector2i(3, 3))
	assert_eq(path.size(), 3, "three diagonal steps")
	assert_eq(path[path.size() - 1], Vector2i(3, 3))
	assert_false(path.has(Vector2i(0, 0)))


func test_path_length_equals_flood_cost_and_each_step_is_adjacent() -> void:
	var board := _open(7, 7)
	board.set_tile(Vector2i(3, 3), BoardDef.Tile.PILLAR)
	board.set_tile(Vector2i(3, 2), BoardDef.Tile.PILLAR)
	var result := Grid.flood(board, Vector2i(0, 0), 20)
	for target: Vector2i in result.cost:
		if target == Vector2i(0, 0):
			continue
		var path := Grid.path_to(result, target)
		assert_eq(path.size(), result.cost[target], "target %s" % target)
		var prev := Vector2i(0, 0)
		for cell: Vector2i in path:
			assert_eq(Grid.distance(prev, cell), 1, "step %s -> %s" % [prev, cell])
			prev = cell


func test_path_to_start_or_unreachable_is_empty() -> void:
	var board := _open(5, 5)
	for y: int in 5:
		board.set_tile(Vector2i(2, y), BoardDef.Tile.WALL)
	var result := Grid.flood(board, Vector2i(0, 0), 20)
	assert_eq(Grid.path_to(result, Vector2i(0, 0)).size(), 0)
	assert_eq(Grid.path_to(result, Vector2i(4, 4)).size(), 0)


func test_flood_and_path_are_deterministic() -> void:
	var board := _open(7, 7)
	board.set_tile(Vector2i(3, 3), BoardDef.Tile.PILLAR)
	var a := Grid.path_to(Grid.flood(board, Vector2i(0, 0), 20), Vector2i(6, 6))
	var b := Grid.path_to(Grid.flood(board, Vector2i(0, 0), 20), Vector2i(6, 6))
	assert_eq(a, b)
