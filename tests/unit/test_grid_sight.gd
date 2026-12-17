extends GutTest
## Grid.has_sight and Grid.square: what can be seen and what an area covers.

const ROOM: BoardDef = preload("res://data/boards/boss_room.tres")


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


func test_mirrored_targets_past_the_middle_pillar_are_both_in_sight() -> void:
	# The boss room: from the throne, the lines to (3, 8) and (5, 8) both run exactly along the
	# edge of the middle pillar at (4, 5). They used to disagree.
	var board: BoardDef = ROOM
	assert_true(Grid.has_sight(board, board.throne, Vector2i(3, 8)))
	assert_true(Grid.has_sight(board, board.throne, Vector2i(5, 8)))


func test_sight_in_the_boss_room_is_the_same_in_mirror_image() -> void:
	var board: BoardDef = ROOM
	var last: int = board.width - 1
	for ay: int in board.height:
		for ax: int in board.width:
			for by: int in board.height:
				for bx: int in board.width:
					var a := Vector2i(ax, ay)
					var b := Vector2i(bx, by)
					var seen: bool = Grid.has_sight(board, a, b)
					var mirrored: bool = Grid.has_sight(board, Vector2i(last - ax, ay), Vector2i(last - bx, by))
					if seen != mirrored:
						fail_test("%s -> %s sees %s, its mirror image does not" % [a, b, seen])
						return
	pass_test("mirror-symmetric")


func test_square_covers_the_radius_and_stops_at_the_board_edge() -> void:
	var board := _board(["....", "....", "...."])
	assert_eq(Grid.square(board, Vector2i(1, 1), 1).size(), 9)
	assert_eq(Grid.square(board, Vector2i(0, 0), 1).size(), 4, "a corner has only 4")
	assert_eq(Grid.square(board, Vector2i(1, 1), 0), [Vector2i(1, 1)] as Array[Vector2i])
