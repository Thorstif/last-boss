extends GutTest
## Rules.reachable_tiles and Rules.path_for: where a unit can stop, and the AP that costs.
## The boss has 6 AP and moves 2 tiles per AP, so a fresh turn buys 12 steps.


func _open() -> BattleState:
	return TestBattles.from_text([
		"#########",
		"#B......#",
		"#.......#",
		"#.......#",
		"#########",
	])


func _move(state: BattleState, cells: Array[Vector2i]) -> MoveCommand:
	return MoveCommand.create(state.active().id, cells)


func test_reachable_tiles_cost_matches_distance_and_move_rate() -> void:
	var state := _open()
	var tiles := Rules.reachable_tiles(state, 0)
	assert_eq(tiles[Vector2i(2, 1)], 1, "1 step")
	assert_eq(tiles[Vector2i(3, 1)], 1, "2 steps")
	assert_eq(tiles[Vector2i(4, 1)], 2, "3 steps")
	assert_false(tiles.has(Vector2i(1, 1)), "not its own tile")
	assert_false(tiles.has(Vector2i(0, 1)), "not a wall")


func test_reachable_tiles_shrink_as_ap_is_spent() -> void:
	var state := _open()
	state.unit(0).ap.spend(5)  # 1 AP buys 2 steps
	var tiles := Rules.reachable_tiles(state, 0)
	assert_true(tiles.has(Vector2i(3, 1)))
	assert_false(tiles.has(Vector2i(4, 1)))
	assert_eq(tiles[Vector2i(3, 1)], 1)


func test_pooled_steps_are_reachable_for_free_with_no_ap_left() -> void:
	var state := _open()
	state.unit(0).ap.spend(6)
	state.unit(0).ap.move_pool = 1
	var tiles := Rules.reachable_tiles(state, 0)
	assert_eq(tiles.size(), 3, "(2,1), (1,2) and (2,2) are one step away")
	assert_eq(tiles[Vector2i(2, 1)], 0)


func test_reachable_tiles_exclude_enemies_and_what_lies_behind_a_choke() -> void:
	var state := TestBattles.from_text([
		"#####",
		"B.H..",
		"#####",
	])
	var tiles := Rules.reachable_tiles(state, 0)
	assert_true(tiles.has(Vector2i(1, 1)))
	assert_false(tiles.has(Vector2i(2, 1)), "the enemy's tile")
	assert_false(tiles.has(Vector2i(3, 1)), "behind the enemy in a corridor")


func test_reachable_tiles_include_what_lies_behind_an_ally_but_not_the_ally() -> void:
	var state := TestBattles.from_text([
		"#####",
		"B.M..",
		"#####",
	])
	var tiles := Rules.reachable_tiles(state, 0)
	assert_false(tiles.has(Vector2i(2, 1)), "cannot stop on an ally")
	assert_true(tiles.has(Vector2i(3, 1)), "can walk past it")


func test_every_reachable_tile_has_a_legal_path_of_the_matching_cost() -> void:
	var state := TestBattles.from_text([
		"#########",
		"#B..P...#",
		"#...P...#",
		"#.......#",
		"#########",
	])
	var tiles := Rules.reachable_tiles(state, 0)
	assert_gt(tiles.size(), 10)
	for tile: Vector2i in tiles:
		var path := Rules.path_for(state, 0, tile)
		var command := _move(state, path)
		assert_eq(Rules.illegal_reason(state, command), "", "path to %s" % tile)
		assert_eq(state.unit(0).ap.move_cost(path.size(), 2), tiles[tile], "cost to %s" % tile)


func test_path_for_an_unreachable_tile_is_empty() -> void:
	var state := _open()
	assert_eq(Rules.path_for(state, 0, Vector2i(0, 0)).size(), 0, "a wall")
	assert_eq(Rules.path_for(state, 0, Vector2i(1, 1)).size(), 0, "its own tile")
