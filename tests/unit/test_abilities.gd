extends GutTest
## The Archmage's abilities, from the shipped data (the table in the design document):
##   Arcane Bolt  2 AP, cooldown 0, range 6, one unit in sight, 6 damage
##   Fireball     3 AP, cooldown 2, range 5, tile radius 1, 5 damage and Burning for 2
##   Frost Nova   2 AP, cooldown 3, self radius 1, 3 damage and Chilled for 1
##   Blink        1 AP, cooldown 2, range 4, empty tile in sight, teleport
## The boss is on the left of each picture and always unit 0; heroes are 1, 2, ... in reading order.


func _cast(state: BattleState, ability: StringName, target: Vector2i) -> Array[BattleEvent]:
	return Rules.apply(state, CastCommand.create(0, ability, target))


func _why(state: BattleState, ability: StringName, target: Vector2i) -> String:
	return Rules.illegal_reason(state, CastCommand.create(0, ability, target))


func _kinds(events: Array[BattleEvent]) -> Array[int]:
	var kinds: Array[int] = []
	for event: BattleEvent in events:
		kinds.append(event.kind)
	return kinds


# --- Arcane Bolt ---------------------------------------------------------------------


func test_bolt_deals_6_damage_for_2_ap_and_reports_it() -> void:
	var state := TestBattles.from_text(["B..H"])
	var events := _cast(state, &"arcane_bolt", Vector2i(3, 0))
	assert_eq(state.unit(1).hp, 14)
	assert_eq(state.unit(0).ap.current, 4)
	assert_eq(_kinds(events), [
		BattleEvent.Kind.ABILITY_CAST, BattleEvent.Kind.AP_CHANGED, BattleEvent.Kind.DAMAGE,
	] as Array[int])
	assert_eq(events[2].unit_id, 1)
	assert_eq(events[2].amount, 6)
	assert_eq(events[2].result, 14, "health after the hit")


func test_bolt_has_no_cooldown() -> void:
	var state := TestBattles.from_text(["B..H"])
	_cast(state, &"arcane_bolt", Vector2i(3, 0))
	assert_eq(_why(state, &"arcane_bolt", Vector2i(3, 0)), "")


func test_bolt_range_is_6() -> void:
	var state := TestBattles.from_text(["B......H"])
	assert_ne(_why(state, &"arcane_bolt", Vector2i(7, 0)), "", "7 away")
	state.unit(1).pos = Vector2i(6, 0)
	assert_eq(_why(state, &"arcane_bolt", Vector2i(6, 0)), "", "6 away")


func test_bolt_needs_sight() -> void:
	var state := TestBattles.from_text(["B.#.H"])
	assert_ne(_why(state, &"arcane_bolt", Vector2i(4, 0)), "")


func test_bolt_needs_an_enemy_on_the_tile() -> void:
	var state := TestBattles.from_text(["B.M.H"])
	assert_ne(_why(state, &"arcane_bolt", Vector2i(1, 0)), "", "empty tile")
	assert_ne(_why(state, &"arcane_bolt", Vector2i(2, 0)), "", "an ally")
	assert_ne(_why(state, &"arcane_bolt", Vector2i(0, 0)), "", "itself")
	assert_eq(_why(state, &"arcane_bolt", Vector2i(4, 0)), "")


func test_bolt_needs_the_ap() -> void:
	var state := TestBattles.from_text(["B..H"])
	state.unit(0).ap.spend(5)
	assert_string_contains(_why(state, &"arcane_bolt", Vector2i(3, 0)), "not enough AP")


func test_only_the_active_unit_can_cast() -> void:
	var state := TestBattles.from_text(["B..H"])
	var command := CastCommand.create(1, &"arcane_bolt", Vector2i(0, 0))
	assert_string_contains(Rules.illegal_reason(state, command), "not this unit's turn")


func test_an_unknown_ability_is_illegal() -> void:
	var state := TestBattles.from_text(["B..H"])
	assert_string_contains(_why(state, &"meteor", Vector2i(3, 0)), "unknown ability")


func test_a_killing_bolt_reports_the_death_and_the_win() -> void:
	var state := TestBattles.from_text(["B..H"])
	state.unit(1).hp = 5
	var events := _cast(state, &"arcane_bolt", Vector2i(3, 0))
	assert_false(state.unit(1).is_alive())
	assert_eq(state.unit(1).hp, 0, "health never goes below 0")
	assert_eq(_kinds(events).slice(-3), [
		BattleEvent.Kind.DAMAGE, BattleEvent.Kind.UNIT_DIED, BattleEvent.Kind.BATTLE_ENDED,
	] as Array[int])
	assert_eq(events[-1].result, Team.BOSS)
	assert_eq(state.winner(), Team.BOSS)


func test_nothing_can_be_cast_once_the_battle_is_over() -> void:
	var state := TestBattles.from_text(["B..H"])
	state.unit(1).hp = 0
	assert_string_contains(_why(state, &"arcane_bolt", Vector2i(3, 0)), "over")
