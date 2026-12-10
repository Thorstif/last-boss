extends GutTest
## BoardDef: bounds, tile lookup, and blocking rules.


func test_new_board_is_all_floor() -> void:
	var board := BoardDef.new(4, 3)
	for y: int in 3:
		for x: int in 4:
			assert_eq(board.tile_at(Vector2i(x, y)), BoardDef.Tile.FLOOR)
	assert_eq(board.tiles.size(), 12)


func test_in_bounds_edges() -> void:
	var board := BoardDef.new(4, 3)
	assert_true(board.in_bounds(Vector2i(0, 0)))
	assert_true(board.in_bounds(Vector2i(3, 2)))
	assert_false(board.in_bounds(Vector2i(4, 2)))
	assert_false(board.in_bounds(Vector2i(3, 3)))
	assert_false(board.in_bounds(Vector2i(-1, 0)))
	assert_false(board.in_bounds(Vector2i(0, -1)))


func test_out_of_bounds_blocks_move_and_sight() -> void:
	var board := BoardDef.new(4, 3)
	assert_true(board.blocks_move(Vector2i(-1, 0)))
	assert_true(board.blocks_move(Vector2i(4, 0)))
	assert_true(board.blocks_sight(Vector2i(0, 3)))
	assert_eq(board.tile_at(Vector2i(99, 99)), BoardDef.Tile.WALL)


func test_wall_and_pillar_block_but_floor_does_not() -> void:
	var board := BoardDef.new(4, 3)
	board.set_tile(Vector2i(1, 1), BoardDef.Tile.WALL)
	board.set_tile(Vector2i(2, 1), BoardDef.Tile.PILLAR)
	assert_true(board.blocks_move(Vector2i(1, 1)))
	assert_true(board.blocks_sight(Vector2i(1, 1)))
	assert_true(board.blocks_move(Vector2i(2, 1)))
	assert_true(board.blocks_sight(Vector2i(2, 1)))
	assert_false(board.blocks_move(Vector2i(0, 0)))
	assert_false(board.blocks_sight(Vector2i(0, 0)))


func test_set_tile_is_row_major_and_does_not_touch_neighbours() -> void:
	var board := BoardDef.new(4, 3)
	board.set_tile(Vector2i(3, 0), BoardDef.Tile.WALL)
	assert_eq(board.tile_at(Vector2i(3, 0)), BoardDef.Tile.WALL)
	assert_eq(board.tile_at(Vector2i(0, 1)), BoardDef.Tile.FLOOR)  # next row, same index+1
	assert_eq(board.tile_at(Vector2i(2, 0)), BoardDef.Tile.FLOOR)
