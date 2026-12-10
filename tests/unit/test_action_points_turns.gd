extends GutTest
## Per-turn AP: allowance, banking, the cap, and paying for movement.
## Numbers follow the systems document: boss 6 AP and banks 2, heroes 4 and bank none.


func _boss() -> ActionPointPool:
	return ActionPointPool.new(6, 2)


func _hero() -> ActionPointPool:
	return ActionPointPool.new(4, 0)


# --- allowance, bank and cap ---------------------------------------------------


func test_a_new_boss_pool_has_six_ap_and_a_cap_of_eight() -> void:
	var ap := _boss()
	assert_eq(ap.current, 6)
	assert_eq(ap.maximum, 8)
	assert_eq(ap.banked, 0)


func test_unused_ap_carry_over_up_to_the_bank_limit() -> void:
	var ap := _boss()
	ap.spend(1)  # 5 left
	ap.end_turn()
	assert_eq(ap.banked, 2, "5 unused, but only 2 can be banked")
	var small := _boss()
	small.spend(5)  # 1 left
	small.end_turn()
	assert_eq(small.banked, 1)
	var none := _boss()
	none.spend(6)
	none.end_turn()
	assert_eq(none.banked, 0)


func test_next_turn_gives_the_allowance_plus_the_bank_capped_at_eight() -> void:
	var ap := _boss()
	ap.spend(1)
	ap.end_turn()
	ap.start_turn()
	assert_eq(ap.current, 8, "6 + 2 banked")
	assert_eq(ap.banked, 0, "the bank is emptied")


func test_banked_ap_last_only_one_turn() -> void:
	var ap := _boss()
	ap.end_turn()  # bank 2
	ap.start_turn()  # 8
	ap.end_turn()  # 8 unused: bank 2 again
	assert_eq(ap.banked, 2)
	ap.start_turn()
	ap.spend(ap.current)
	ap.end_turn()
	ap.start_turn()
	assert_eq(ap.current, 6, "spent everything, so nothing carried over")


func test_heroes_bank_nothing() -> void:
	var ap := _hero()
	ap.end_turn()
	assert_eq(ap.banked, 0)
	ap.start_turn()
	assert_eq(ap.current, 4)
	assert_eq(ap.maximum, 4)


func test_start_turn_never_exceeds_the_cap() -> void:
	var ap := _boss()
	ap.banked = 99  # impossible in play; the cap must still hold
	ap.start_turn()
	assert_eq(ap.current, 8)


func test_wasted_if_ended_counts_ap_past_the_bank() -> void:
	var boss := _boss()
	assert_eq(boss.wasted_if_ended(), 4, "6 AP, 2 bankable")
	boss.spend(4)
	assert_eq(boss.wasted_if_ended(), 0, "2 left, all bankable")
	assert_eq(_hero().wasted_if_ended(), 4, "heroes lose everything")


func test_start_turn_emits_changed_with_the_new_values() -> void:
	var ap := _boss()
	ap.end_turn()
	watch_signals(ap)
	ap.start_turn()
	assert_signal_emitted_with_parameters(ap, "changed", [8, 8])


# --- movement cost -------------------------------------------------------------


func test_move_cost_rounds_up_to_whole_ap() -> void:
	var ap := _boss()
	assert_eq(ap.move_cost(0, 2), 0)
	assert_eq(ap.move_cost(1, 2), 1)
	assert_eq(ap.move_cost(2, 2), 1)
	assert_eq(ap.move_cost(3, 2), 2)
	assert_eq(ap.move_cost(4, 2), 2)
	assert_eq(ap.move_cost(5, 2), 3)
	assert_eq(ap.move_cost(4, 3), 2, "ceil(4 / 3), not the rounded-down 1")


func test_three_steps_at_rate_two_cost_two_ap_and_leave_one_step() -> void:
	var ap := _boss()
	assert_true(ap.spend_move(3, 2))
	assert_eq(ap.current, 4)
	assert_eq(ap.move_pool, 1)


func test_steps_left_in_the_pool_are_free_to_use() -> void:
	var ap := _boss()
	ap.spend_move(3, 2)  # pool now 1
	assert_eq(ap.move_cost(1, 2), 0)
	assert_true(ap.spend_move(1, 2))
	assert_eq(ap.current, 4, "no AP spent")
	assert_eq(ap.move_pool, 0)
	assert_eq(ap.move_cost(2, 2), 1, "a fresh pool is needed again")


func test_the_pool_counts_towards_a_longer_walk() -> void:
	var ap := _boss()
	ap.move_pool = 1
	assert_eq(ap.move_cost(3, 2), 1, "1 step from the pool, 2 more cost 1 AP")


func test_an_unaffordable_move_changes_nothing() -> void:
	var ap := _boss()
	ap.spend(5)  # 1 AP left
	watch_signals(ap)
	assert_false(ap.spend_move(5, 2), "5 steps need 3 AP")
	assert_eq(ap.current, 1)
	assert_eq(ap.move_pool, 0)
	assert_signal_not_emitted(ap, "changed")


func test_a_move_rate_of_zero_cannot_walk_unless_the_pool_covers_it() -> void:
	var ap := _boss()
	assert_eq(ap.move_cost(1, 0), -1)
	assert_false(ap.spend_move(1, 0))
	assert_eq(ap.current, 6)
	ap.move_pool = 1
	assert_true(ap.spend_move(1, 0), "already paid for")


func test_empty_or_negative_walks_are_rejected() -> void:
	var ap := _boss()
	assert_false(ap.spend_move(0, 2))
	assert_false(ap.spend_move(-3, 2))
	assert_eq(ap.current, 6)


func test_unwalked_steps_do_not_survive_the_turn() -> void:
	var ap := _boss()
	ap.spend_move(3, 2)
	assert_eq(ap.move_pool, 1)
	ap.end_turn()
	ap.start_turn()
	assert_eq(ap.move_pool, 0)


func test_spend_move_emits_changed() -> void:
	var ap := _boss()
	watch_signals(ap)
	ap.spend_move(2, 2)
	assert_signal_emitted_with_parameters(ap, "changed", [5, 8])
