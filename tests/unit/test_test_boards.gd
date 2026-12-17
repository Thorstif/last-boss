extends GutTest
## The TestBoards helper itself: a wrong helper would make every board test lie.


func test_parses_size_tiles_throne_and_doors() -> void:
	var board := TestBoards.from_text([
		"#T#",
		"P.#",
		"D.D",
	])
	assert_eq(board.width, 3)
	assert_eq(board.height, 3)
	assert_eq(board.tile_at(Vector2i(0, 0)), BoardDef.Tile.WALL)
	assert_eq(board.tile_at(Vector2i(0, 1)), BoardDef.Tile.PILLAR)
	assert_eq(board.tile_at(Vector2i(1, 1)), BoardDef.Tile.FLOOR)
	assert_eq(board.throne, Vector2i(1, 0))
	assert_eq(board.tile_at(board.throne), BoardDef.Tile.FLOOR, "throne is a floor tile")
	assert_eq(board.doors, [Vector2i(0, 2), Vector2i(2, 2)] as Array[Vector2i])
	assert_eq(board.tile_at(Vector2i(0, 2)), BoardDef.Tile.WALL, "a gateway is wall to the rules")


func test_the_picture_is_not_transposed() -> void:
	var board := TestBoards.from_text([
		"...#",
		"....",
	])
	assert_eq(board.width, 4)
	assert_eq(board.height, 2)
	assert_true(board.blocks_move(Vector2i(3, 0)), "the wall is top right")
	assert_false(board.blocks_move(Vector2i(3, 1)))


func test_a_picture_works_with_grid_rules() -> void:
	var board := TestBoards.from_text([
		"B#",
		"..",
	])
	# 'B' is not in the legend, so it is plain floor. The wall is east of the start.
	assert_false(Grid.can_step(board, Vector2i(0, 0), Vector2i(1, 1)), "diagonal cuts the wall corner")
	assert_true(Grid.can_step(board, Vector2i(0, 0), Vector2i(0, 1)))
