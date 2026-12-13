extends GutTest
## Hero abilities from the shipped data (design document table, basic actions only):
##   Knight Strike 2 AP, adjacent, 3 damage      Ranger Shot 2 AP, range 6, needs sight, 3 damage
##   Cleric Mend 2 AP, range 4, heal 6           Cleric Smite 2 AP, range 4, 2 damage
## Units are numbered in reading order with the boss first.


## Ends turns until it is unit `id`'s turn.
func _turn_of(state: BattleState, id: int) -> void:
	while state.active().id != id:
		Rules.apply(state, EndTurnCommand.create(state.active().id))


func _cast(state: BattleState, who: int, ability: StringName, target: Vector2i) -> Array[BattleEvent]:
	return Rules.apply(state, CastCommand.create(who, ability, target))


func _why(state: BattleState, who: int, ability: StringName, target: Vector2i) -> String:
	return Rules.illegal_reason(state, CastCommand.create(who, ability, target))


func test_strike_hits_an_adjacent_enemy_for_3() -> void:
	var state := TestBattles.from_text(["BK"])
	_turn_of(state, 1)
	var before: int = state.unit(1).ap.current
	_cast(state, 1, &"strike", Vector2i(0, 0))
	assert_eq(state.unit(0).hp, 57)
	assert_eq(state.unit(1).ap.current, before - 2, "Strike costs 2 AP")


func test_strike_reaches_diagonals_but_not_two_tiles() -> void:
	var diagonal := TestBattles.from_text(["B.", ".K"])
	_turn_of(diagonal, 1)
	assert_eq(_why(diagonal, 1, &"strike", Vector2i(0, 0)), "")
	var far := TestBattles.from_text(["B.K"])
	_turn_of(far, 1)
	assert_ne(_why(far, 1, &"strike", Vector2i(0, 0)), "")


func test_shot_is_3_damage_at_range_6_with_sight() -> void:
	var state := TestBattles.from_text(["B.....R"])
	_turn_of(state, 1)
	_cast(state, 1, &"shot", Vector2i(0, 0))
	assert_eq(state.unit(0).hp, 57)
	var far := TestBattles.from_text(["B......R"])
	_turn_of(far, 1)
	assert_ne(_why(far, 1, &"shot", Vector2i(0, 0)), "", "7 away")
	var blocked := TestBattles.from_text(["B.#..R"])
	_turn_of(blocked, 1)
	assert_ne(_why(blocked, 1, &"shot", Vector2i(0, 0)), "", "a wall in the way")


func test_smite_is_2_damage_at_range_4() -> void:
	var state := TestBattles.from_text(["B...C"])
	_turn_of(state, 1)
	_cast(state, 1, &"smite", Vector2i(0, 0))
	assert_eq(state.unit(0).hp, 58)
	var far := TestBattles.from_text(["B....C"])
	_turn_of(far, 1)
	assert_ne(_why(far, 1, &"smite", Vector2i(0, 0)), "")


func test_mend_heals_6_and_reports_the_new_health() -> void:
	var state := TestBattles.from_text(["B.K.C"])
	state.unit(1).hp = 10
	_turn_of(state, 2)
	var events := _cast(state, 2, &"mend", Vector2i(2, 0))
	assert_eq(state.unit(1).hp, 16)
	var heals := events.filter(func(e: BattleEvent) -> bool: return e.kind == BattleEvent.Kind.HEAL)
	assert_eq(heals.size(), 1)
	assert_eq(heals[0].unit_id, 1)
	assert_eq(heals[0].amount, 6)
	assert_eq(heals[0].result, 16)
	assert_eq(heals[0].source_id, 2)


func test_mend_never_heals_past_the_maximum_and_reports_only_what_was_restored() -> void:
	var state := TestBattles.from_text(["B.K.C"])
	state.unit(1).hp = 28
	_turn_of(state, 2)
	var events := _cast(state, 2, &"mend", Vector2i(2, 0))
	assert_eq(state.unit(1).hp, 30)
	var heals := events.filter(func(e: BattleEvent) -> bool: return e.kind == BattleEvent.Kind.HEAL)
	assert_eq(heals[0].amount, 2)


func test_mend_targets_allies_including_the_caster_but_never_enemies() -> void:
	var state := TestBattles.from_text(["B.K.C"])
	_turn_of(state, 2)
	assert_eq(_why(state, 2, &"mend", Vector2i(2, 0)), "", "an ally")
	assert_eq(_why(state, 2, &"mend", Vector2i(4, 0)), "", "itself")
	assert_ne(_why(state, 2, &"mend", Vector2i(0, 0)), "", "the boss")
	assert_ne(_why(state, 2, &"mend", Vector2i(1, 0)), "", "an empty tile")


func test_mend_needs_range_4_and_sight() -> void:
	var state := TestBattles.from_text(["BK....C"])
	_turn_of(state, 2)
	assert_ne(_why(state, 2, &"mend", Vector2i(1, 0)), "", "5 away")
	var blocked := TestBattles.from_text(["BK#C"])
	_turn_of(blocked, 2)
	assert_ne(_why(blocked, 2, &"mend", Vector2i(1, 0)), "", "a wall between")


func test_the_boss_cannot_use_a_heros_ability() -> void:
	var state := TestBattles.from_text(["BK"])
	assert_string_contains(_why(state, 0, &"strike", Vector2i(1, 0)), "unknown ability")


func test_healing_a_dead_unit_is_not_possible() -> void:
	var state := TestBattles.from_text(["B.K.C"])
	state.unit(1).hp = 0
	_turn_of(state, 2)
	assert_ne(_why(state, 2, &"mend", Vector2i(2, 0)), "", "no living ally there")
