extends GutTest
## Cooldowns and statuses over turns. Durations count the unit's own turns: a cooldown of 2
## set on turn N is gone at the start of turn N + 2; Burning hurts at the start of the
## afflicted unit's turn; every status loses a turn at the end of its owner's turn.


func _cast(state: BattleState, ability: StringName, target: Vector2i) -> void:
	Rules.apply(state, CastCommand.create(0, ability, target))


## Boss ends its turn; heroes pass; the boss is up again.
func _round(state: BattleState) -> void:
	while true:
		Rules.apply(state, EndTurnCommand.create(state.active().id))
		if state.active().id == 0:
			return


func _why(state: BattleState, ability: StringName, target: Vector2i) -> String:
	return Rules.illegal_reason(state, CastCommand.create(0, ability, target))


func test_a_cooldown_blocks_the_ability_until_enough_of_its_owners_turns_pass() -> void:
	var state := TestBattles.from_text(["B...H"])
	_cast(state, &"fireball", Vector2i(4, 0))
	assert_eq(state.unit(0).cooldowns[&"fireball"], 2)
	assert_string_contains(_why(state, &"fireball", Vector2i(4, 0)), "cooldown")
	_round(state)
	assert_string_contains(_why(state, &"fireball", Vector2i(4, 0)), "cooldown")
	_round(state)
	assert_eq(_why(state, &"fireball", Vector2i(4, 0)), "", "ready on turn N + 2")
	assert_false(state.unit(0).cooldowns.has(&"fireball"))


func test_other_abilities_are_unaffected_by_a_cooldown() -> void:
	var state := TestBattles.from_text(["B...H"])
	_cast(state, &"fireball", Vector2i(4, 0))
	assert_eq(_why(state, &"arcane_bolt", Vector2i(4, 0)), "")


func test_burning_hurts_at_the_start_of_the_victims_turn_for_two_turns() -> void:
	var state := TestBattles.from_text(["B...H"])
	_cast(state, &"fireball", Vector2i(4, 0))
	assert_eq(state.unit(1).hp, 15)
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.unit(1).hp, 13, "turn 1 of burning")
	Rules.apply(state, EndTurnCommand.create(1))
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.unit(1).hp, 11, "turn 2 of burning")
	Rules.apply(state, EndTurnCommand.create(1))
	assert_false(state.unit(1).statuses.has(Status.BURNING), "it wears off after two turns")
	Rules.apply(state, EndTurnCommand.create(0))
	Rules.apply(state, EndTurnCommand.create(1))
	assert_eq(state.unit(1).hp, 11, "no third tick")


func test_burning_reports_its_damage_and_the_status_ending() -> void:
	var state := TestBattles.from_text(["B...H"])
	_cast(state, &"fireball", Vector2i(4, 0))
	var first := Rules.apply(state, EndTurnCommand.create(0))
	var burn := first.filter(func(e: BattleEvent) -> bool: return e.kind == BattleEvent.Kind.DAMAGE)
	assert_eq(burn.size(), 1)
	assert_eq(burn[0].unit_id, 1)
	assert_eq(burn[0].amount, 2)
	Rules.apply(state, EndTurnCommand.create(1))
	Rules.apply(state, EndTurnCommand.create(0))
	var last := Rules.apply(state, EndTurnCommand.create(1))
	var gone := last.filter(func(e: BattleEvent) -> bool: return e.kind == BattleEvent.Kind.STATUS_REMOVED)
	assert_eq(gone.size(), 1)
	assert_eq(gone[0].ref, Status.BURNING)


func test_a_unit_that_burns_to_death_loses_its_turn_and_the_battle_can_end() -> void:
	var state := TestBattles.from_text(["B...HH"])
	_cast(state, &"fireball", Vector2i(4, 0))
	state.unit(1).hp = 2
	var events := Rules.apply(state, EndTurnCommand.create(0))
	assert_false(state.unit(1).is_alive())
	assert_eq(state.active().id, 2, "the dead hero's turn passed to the next hero")
	assert_true(events.any(func(e: BattleEvent) -> bool: return e.kind == BattleEvent.Kind.UNIT_DIED))


func test_the_last_hero_burning_to_death_ends_the_battle() -> void:
	var state := TestBattles.from_text(["B...H"])
	_cast(state, &"fireball", Vector2i(4, 0))
	state.unit(1).hp = 2
	var events := Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.winner(), Team.BOSS)
	assert_eq(events[-1].kind, BattleEvent.Kind.BATTLE_ENDED)


func test_chilled_doubles_what_steps_cost_for_one_of_its_turns() -> void:
	var state := TestBattles.from_text(["BH"])
	_cast(state, &"frost_nova", Vector2i(0, 0))
	var hero: UnitState = state.unit(1)
	hero.def.move_rate = 1
	assert_eq(hero.move_cost(3), 6, "2 AP a step")
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(hero.move_cost(3), 6, "still chilled on its own turn")
	Rules.apply(state, EndTurnCommand.create(1))
	assert_eq(hero.move_cost(3), 3, "back to 1 AP a step once that turn is over")


func test_chilled_at_two_tiles_per_ap_is_one_tile_per_ap() -> void:
	var state := TestBattles.from_text(["BH"])
	var hero: UnitState = state.unit(1)
	hero.statuses[Status.CHILLED] = 1
	assert_eq(hero.move_rate(), 2)
	assert_eq(hero.move_cost(4), 4, "as when Chilled took a tile per AP off a rate of 2")


func test_a_chilled_unit_reaches_less_far() -> void:
	var state := TestBattles.from_text(["B....H"])
	state.unit(0).statuses[Status.CHILLED] = 1
	var tiles := Rules.reachable_tiles(state, 0)
	assert_true(tiles.has(Vector2i(4, 0)))
	assert_eq(tiles[Vector2i(4, 0)], 4, "4 steps at 2 per 2 AP")
	assert_false(tiles.has(Vector2i(7, 0)), "6 AP buys 6 steps, not 12")


func test_reapplying_a_status_refreshes_it_to_the_longer_duration() -> void:
	var state := TestBattles.from_text(["B...H"])
	state.unit(1).statuses[Status.BURNING] = 1
	_cast(state, &"fireball", Vector2i(4, 0))
	assert_eq(state.unit(1).statuses[Status.BURNING], 2)
	state.unit(1).statuses[Status.BURNING] = 5
	state.unit(0).ap.refill()
	state.unit(0).cooldowns.clear()
	_cast(state, &"fireball", Vector2i(4, 0))
	assert_eq(state.unit(1).statuses[Status.BURNING], 5, "never shortened")


func test_clone_copies_cooldowns_and_statuses() -> void:
	var state := TestBattles.from_text(["B...H"])
	state.unit(0).cooldowns[&"blink"] = 2
	state.unit(1).statuses[Status.BURNING] = 2
	var copy := state.clone()
	copy.unit(0).cooldowns[&"blink"] = 0
	copy.unit(1).statuses.clear()
	assert_eq(state.unit(0).cooldowns[&"blink"], 2)
	assert_eq(state.unit(1).statuses[Status.BURNING], 2)
