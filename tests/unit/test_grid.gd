extends GutTest
## Grid: 8-way distance and single-step rules.

const CENTRE := Vector2i(2, 2)


func _open(w: int = 5, h: int = 5) -> BoardDef:
	return BoardDef.new(w, h)


func _cells(list: Array[Vector2i]) -> Dictionary:
	var cell_set: Dictionary = {}
	for cell: Vector2i in list:
		cell_set[cell] = true
	return cell_set


# --- distance -------------------------------------------------------------


func test_distance_is_the_larger_axis_gap() -> void:
	assert_eq(Grid.distance(Vector2i(0, 0), Vector2i(0, 0)), 0)
	assert_eq(Grid.distance(Vector2i(0, 0), Vector2i(3, 1)), 3)
	assert_eq(Grid.distance(Vector2i(0, 0), Vector2i(2, 5)), 5)
	assert_eq(Grid.distance(Vector2i(4, 4), Vector2i(1, 1)), 3)


func test_distance_is_symmetric() -> void:
	var a := Vector2i(1, 7)
	var b := Vector2i(6, 2)
	assert_eq(Grid.distance(a, b), Grid.distance(b, a))


# --- can_step -------------------------------------------------------------


func test_can_step_in_all_eight_directions_on_open_floor() -> void:
	var board := _open()
	for dir: Vector2i in Grid.DIRS:
		assert_true(Grid.can_step(board, CENTRE, dir), "dir %s" % dir)


func test_cannot_step_into_wall_or_pillar() -> void:
	var board := _open()
	board.set_tile(Vector2i(3, 2), BoardDef.Tile.WALL)
	board.set_tile(Vector2i(1, 2), BoardDef.Tile.PILLAR)
	assert_false(Grid.can_step(board, CENTRE, Vector2i(1, 0)))
	assert_false(Grid.can_step(board, CENTRE, Vector2i(-1, 0)))


func test_cannot_step_off_the_board() -> void:
	var board := _open()
	assert_false(Grid.can_step(board, Vector2i(0, 0), Vector2i(-1, 0)))
	assert_false(Grid.can_step(board, Vector2i(0, 0), Vector2i(-1, -1)))
	assert_false(Grid.can_step(board, Vector2i(4, 4), Vector2i(0, 1)))


func test_cannot_step_onto_an_enemy() -> void:
	var board := _open()
	var enemies := _cells([Vector2i(3, 2)])
	assert_false(Grid.can_step(board, CENTRE, Vector2i(1, 0), enemies))
	assert_true(Grid.can_step(board, CENTRE, Vector2i(-1, 0), enemies))


func test_diagonal_cannot_cut_a_wall_corner_on_either_side() -> void:
	var board := _open()
	board.set_tile(Vector2i(3, 2), BoardDef.Tile.WALL)  # east of centre
	assert_false(Grid.can_step(board, CENTRE, Vector2i(1, 1)), "south-east blocked by east wall")
	assert_false(Grid.can_step(board, CENTRE, Vector2i(1, -1)), "north-east blocked by east wall")
	assert_true(Grid.can_step(board, CENTRE, Vector2i(-1, 1)), "south-west still open")

	var board2 := _open()
	board2.set_tile(Vector2i(2, 3), BoardDef.Tile.PILLAR)  # south of centre
	assert_false(Grid.can_step(board2, CENTRE, Vector2i(1, 1)), "south-east blocked by south pillar")
	assert_false(Grid.can_step(board2, CENTRE, Vector2i(-1, 1)), "south-west blocked by south pillar")
	assert_true(Grid.can_step(board2, CENTRE, Vector2i(1, -1)), "north-east still open")


func test_units_do_not_block_diagonals() -> void:
	var board := _open()
	var enemies := _cells([Vector2i(3, 2), Vector2i(2, 3)])
	assert_true(Grid.can_step(board, CENTRE, Vector2i(1, 1), enemies))
