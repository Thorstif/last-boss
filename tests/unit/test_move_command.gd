extends GutTest
## MoveCommand through Rules: legality, AP cost, events, previews and reachable tiles.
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


# --- applying a move -------------------------------------------------------------


func test_three_steps_cost_two_ap_leave_one_step_and_move_the_boss() -> void:
	var state := _open()
	var command := _move(state, [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)])
	assert_eq(Rules.illegal_reason(state, command), "")
	Rules.apply(state, command)
	var boss: UnitState = state.unit(0)
	assert_eq(boss.pos, Vector2i(4, 1))
	assert_eq(boss.ap.current, 4)
	assert_eq(boss.ap.move_pool, 1)


func test_the_spare_step_is_free_and_the_next_one_costs_ap_again() -> void:
	var state := _open()
	Rules.apply(state, _move(state, [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]))
	Rules.apply(state, _move(state, [Vector2i(5, 1)]))
	assert_eq(state.unit(0).ap.current, 4, "the pooled step cost nothing")
	assert_eq(state.unit(0).ap.move_pool, 0)
	Rules.apply(state, _move(state, [Vector2i(6, 1)]))
	assert_eq(state.unit(0).ap.current, 3)
	assert_eq(state.unit(0).ap.move_pool, 1)


func test_a_move_reports_what_happened_with_results() -> void:
	var state := _open()
	var events := Rules.apply(state, _move(state, [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]))
	assert_eq(events.size(), 2)
	assert_eq(events[0].kind, BattleEvent.Kind.UNIT_MOVED)
	assert_eq(events[0].unit_id, 0)
	assert_eq(events[0].tiles, [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)] as Array[Vector2i])
	assert_eq(events[0].amount, 2, "AP spent")
	assert_eq(events[0].result, 4, "AP left")
	assert_eq(events[1].kind, BattleEvent.Kind.AP_CHANGED)
	assert_eq(events[1].amount, -2)
	assert_eq(events[1].result, 4)


func test_a_move_paid_from_the_pool_emits_no_ap_event() -> void:
	var state := _open()
	Rules.apply(state, _move(state, [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]))
	var events := Rules.apply(state, _move(state, [Vector2i(5, 1)]))
	assert_eq(events.size(), 1)
	assert_eq(events[0].kind, BattleEvent.Kind.UNIT_MOVED)
	assert_eq(events[0].amount, 0)


func test_preview_reports_the_events_but_changes_nothing() -> void:
	var state := _open()
	var events := Rules.preview(state, _move(state, [Vector2i(2, 1), Vector2i(3, 1)]))
	assert_eq(events[0].kind, BattleEvent.Kind.UNIT_MOVED)
	assert_eq(state.unit(0).pos, Vector2i(1, 1))
	assert_eq(state.unit(0).ap.current, 6)


# --- illegal moves ----------------------------------------------------------------


func test_an_empty_path_is_illegal() -> void:
	var state := _open()
	assert_ne(Rules.illegal_reason(state, _move(state, [])), "")


func test_a_step_that_is_not_adjacent_is_illegal() -> void:
	var state := _open()
	assert_string_contains(Rules.illegal_reason(state, _move(state, [Vector2i(3, 1)])), "not next to")


func test_walking_into_a_wall_is_illegal() -> void:
	var state := _open()
	assert_string_contains(Rules.illegal_reason(state, _move(state, [Vector2i(0, 1)])), "cannot step")


func test_a_diagonal_cannot_cut_a_wall_corner() -> void:
	var state := TestBattles.from_text([
		"B#",
		"..",
	])
	assert_string_contains(Rules.illegal_reason(state, _move(state, [Vector2i(1, 1)])), "cannot step")


func test_a_path_that_ends_where_it_started_is_illegal() -> void:
	var state := _open()
	var loop: Array[Vector2i] = [Vector2i(2, 1), Vector2i(1, 1)]
	assert_string_contains(Rules.illegal_reason(state, _move(state, loop)), "ends where it starts")


func test_a_move_needs_the_ap_to_pay_for_it() -> void:
	var state := _open()
	state.unit(0).ap.spend(5)  # 1 AP: two steps, no more
	var two: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1)]
	var three: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]
	assert_eq(Rules.illegal_reason(state, _move(state, two)), "")
	assert_string_contains(Rules.illegal_reason(state, _move(state, three)), "not enough AP")


func test_only_the_active_unit_may_move() -> void:
	var state := TestBattles.from_text(["B.H"])
	var command := MoveCommand.create(1, [Vector2i(1, 0)] as Array[Vector2i])
	assert_string_contains(Rules.illegal_reason(state, command), "not this unit's turn")


func test_nothing_moves_once_the_battle_is_over() -> void:
	var state := TestBattles.from_text(["B.H"])
	state.unit(1).hp = 0  # the only hero is dead: the boss has won
	assert_string_contains(Rules.illegal_reason(state, _move(state, [Vector2i(1, 0)])), "over")


# --- enemies and allies -----------------------------------------------------------


func test_a_move_cannot_end_on_or_pass_through_an_enemy() -> void:
	var state := TestBattles.from_text(["B.H.."])
	var onto: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0)]
	var through: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	assert_ne(Rules.illegal_reason(state, _move(state, onto)), "")
	assert_ne(Rules.illegal_reason(state, _move(state, through)), "")


func test_a_move_can_pass_through_an_ally_but_not_end_on_one() -> void:
	var state := TestBattles.from_text(["B.M.."])
	var through: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	var onto: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0)]
	assert_eq(Rules.illegal_reason(state, _move(state, through)), "")
	assert_string_contains(Rules.illegal_reason(state, _move(state, onto)), "occupied")
