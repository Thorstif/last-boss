extends GutTest
## BattleState and UnitState: cloning, lookups and the win condition.


func _state() -> BattleState:
	return TestBattles.from_text([
		"#####",
		"#B.H#",
		"#...#",
		"#M..#",
		"#####",
	])


func test_a_clone_changed_after_copying_leaves_the_original_untouched() -> void:
	var original := _state()
	var copy := original.clone()
	var boss: UnitState = copy.unit(0)
	boss.pos = Vector2i(3, 3)
	boss.hp = 1
	boss.ap.spend(4)
	boss.ap.move_pool = 5
	copy.turn_index = 1
	copy.round_number = 9
	copy.turn_order.append(99)
	var untouched: UnitState = original.unit(0)
	assert_eq(untouched.pos, Vector2i(1, 1))
	assert_eq(untouched.hp, 60)
	assert_eq(untouched.ap.current, 6)
	assert_eq(untouched.ap.move_pool, 0)
	assert_eq(original.turn_index, 0)
	assert_eq(original.round_number, 1)
	assert_eq(original.turn_order.size(), 3)


func test_a_clone_copies_every_unit_as_a_new_object() -> void:
	var original := _state()
	var copy := original.clone()
	assert_eq(copy.units.size(), original.units.size())
	for index: int in original.units.size():
		assert_ne(copy.units[index], original.units[index], "unit %d is a new object" % index)
		assert_ne(copy.units[index].ap, original.units[index].ap, "unit %d has its own AP pool" % index)
		assert_eq(copy.units[index].pos, original.units[index].pos)
		assert_eq(copy.units[index].id, original.units[index].id)


func test_a_clone_shares_the_board_and_definitions() -> void:
	var original := _state()
	var copy := original.clone()
	assert_same(copy.board, original.board)
	assert_same(copy.unit(0).def, original.unit(0).def)


func test_a_clones_ap_pool_does_not_drive_the_real_hud() -> void:
	var original := _state()
	var fired: Array[int] = []
	original.unit(0).ap.changed.connect(func(current: int, _maximum: int) -> void: fired.append(current))
	var copy := original.clone()
	copy.unit(0).ap.spend(2)
	assert_eq(fired.size(), 0, "the real pool's listeners hear nothing from the clone")


func test_unit_lookups() -> void:
	var state := _state()
	assert_eq(state.unit(1).team, Team.HERO)
	assert_null(state.unit(42))
	assert_eq(state.unit_at(Vector2i(1, 1)).id, 0)
	assert_null(state.unit_at(Vector2i(2, 2)), "empty tile")
	assert_eq(state.active().id, 0, "the boss acts first")


func test_dead_units_do_not_occupy_a_tile() -> void:
	var state := _state()
	state.unit(1).hp = 0
	assert_null(state.unit_at(Vector2i(3, 1)))
	assert_eq(state.living(Team.HERO).size(), 0)
	assert_eq(state.living(Team.BOSS).size(), 2)


func test_enemy_and_ally_cells_are_seen_from_the_units_side() -> void:
	var state := _state()
	var boss: UnitState = state.unit(0)
	assert_eq(state.enemy_cells(boss), {Vector2i(3, 1): true})
	assert_eq(state.ally_cells(boss), {Vector2i(1, 3): true}, "the minion, not the boss itself")
	var hero: UnitState = state.unit(1)
	assert_true(state.enemy_cells(hero).has(Vector2i(1, 1)))
	assert_true(state.enemy_cells(hero).has(Vector2i(1, 3)))
	assert_eq(state.ally_cells(hero).size(), 0)


func test_a_battle_with_no_heroes_has_no_winner_yet() -> void:
	var state := TestBattles.from_text(["B."])
	assert_eq(state.winner(), Team.NONE)


func test_the_boss_wins_when_every_hero_is_dead() -> void:
	var state := _state()
	assert_eq(state.winner(), Team.NONE)
	state.unit(1).hp = 0
	assert_eq(state.winner(), Team.BOSS)


func test_the_heroes_win_when_the_boss_is_dead() -> void:
	var state := _state()
	state.unit(0).hp = 0
	assert_eq(state.winner(), Team.HERO)
