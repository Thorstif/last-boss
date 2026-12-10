extends GutTest
## Grid.has_sight and Grid.square: what can be seen and what an area covers.


func _board(rows: Array[String]) -> BoardDef:
	return TestBoards.from_text(rows)


func test_open_floor_is_in_sight_in_every_direction() -> void:
	var board := _board(["....", "....", "...."])
	assert_true(Grid.has_sight(board, Vector2i(0, 0), Vector2i(3, 2)))
	assert_true(Grid.has_sight(board, Vector2i(3, 0), Vector2i(0, 2)))
	assert_true(Grid.has_sight(board, Vector2i(1, 1), Vector2i(1, 1)), "a tile sees itself")


func test_a_wall_blocks_a_straight_line() -> void:
	var board := _board(["..#.."])
	assert_false(Grid.has_sight(board, Vector2i(0, 0), Vector2i(4, 0)))
	assert_true(Grid.has_sight(board, Vector2i(0, 0), Vector2i(1, 0)))


func test_a_pillar_blocks_sight_too() -> void:
	var board := _board([".P."])
	assert_false(Grid.has_sight(board, Vector2i(0, 0), Vector2i(2, 0)))


func test_the_target_tile_itself_never_blocks() -> void:
	var board := _board([".#"])
	assert_true(Grid.has_sight(board, Vector2i(0, 0), Vector2i(1, 0)))


func test_sight_is_symmetric_across_a_whole_board() -> void:
	var board := _board([
		"..........",
		"..P....#..",
		".......P..",
		"..#.......",
		"..........",
	])
	for ay: int in 5:
		for ax: int in 10:
			for by: int in 5:
				for bx: int in 10:
					var a := Vector2i(ax, ay)
					var b := Vector2i(bx, by)
					assert_eq(Grid.has_sight(board, a, b), Grid.has_sight(board, b, a), "%s <-> %s" % [a, b])


func test_square_covers_the_radius_and_stops_at_the_board_edge() -> void:
	var board := _board(["....", "....", "...."])
	assert_eq(Grid.square(board, Vector2i(1, 1), 1).size(), 9)
	assert_eq(Grid.square(board, Vector2i(0, 0), 1).size(), 4, "a corner has only 4")
	assert_eq(Grid.square(board, Vector2i(1, 1), 0), [Vector2i(1, 1)] as Array[Vector2i])
