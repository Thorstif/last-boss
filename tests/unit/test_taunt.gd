extends GutTest
## Knight's Taunt (design: 2 AP, range 3, lasts until the Knight's next turn, cooldown 3): while
## Taunted, a unit's single-target abilities may only target the taunter.
## Layout: boss (0) at the left, Knight (1) two tiles away, Ranger (2) below the Knight.

const PICTURE: Array[String] = ["B.K", "..R"]


func _turn_of(state: BattleState, id: int) -> void:
	while state.active().id != id:
		Rules.apply(state, EndTurnCommand.create(state.active().id))


func _why(state: BattleState, who: int, ability: StringName, target: Vector2i) -> String:
	return Rules.illegal_reason(state, CastCommand.create(who, ability, target))


func _taunted() -> BattleState:
	var state := TestBattles.from_text(PICTURE)
	_turn_of(state, 1)
	Rules.apply(state, CastCommand.create(1, &"taunt", Vector2i(0, 0)))
	return state


func test_taunt_costs_2_ap_has_range_3_and_cooldown_3() -> void:
	var state := _taunted()
	assert_eq(state.unit(1).ap.current, state.unit(1).ap.per_turn - 2, "Taunt costs 2 AP")
	assert_eq(state.unit(1).cooldowns.get(&"taunt"), 3)
	var far := TestBattles.from_text(["B...K"])
	_turn_of(far, 1)
	assert_ne(_why(far, 1, &"taunt", Vector2i(0, 0)), "", "4 tiles is out of range")


func test_taunt_marks_the_boss_as_taunted_by_the_knight() -> void:
	var state := _taunted()
	assert_true(state.unit(0).statuses.has(Status.TAUNTED))
	assert_eq(state.unit(0).taunter, 1)


func test_a_taunted_boss_cannot_bolt_anyone_but_the_taunter() -> void:
	var state := _taunted()
	_turn_of(state, 0)
	assert_ne(_why(state, 0, &"arcane_bolt", Vector2i(2, 1)), "", "the Ranger is off limits")
	assert_eq(_why(state, 0, &"arcane_bolt", Vector2i(2, 0)), "", "the Knight is fine")


func test_taunt_does_not_restrict_area_spells() -> void:
	var state := _taunted()
	_turn_of(state, 0)
	assert_eq(_why(state, 0, &"fireball", Vector2i(2, 1)), "", "tile-targeted spells are free")


func test_taunt_wears_off_after_the_taunted_units_turn() -> void:
	var state := _taunted()
	_turn_of(state, 0)
	Rules.apply(state, EndTurnCommand.create(0))
	assert_false(state.unit(0).statuses.has(Status.TAUNTED))
	assert_eq(state.unit(0).taunter, -1)
	_turn_of(state, 0)
	assert_eq(_why(state, 0, &"arcane_bolt", Vector2i(2, 1)), "", "free again next round")


func test_taunt_lapses_if_the_taunter_dies() -> void:
	var state := _taunted()
	Rules.apply(state, EndTurnCommand.create(1))
	state.unit(1).hp = 0
	_turn_of(state, 0)
	assert_eq(_why(state, 0, &"arcane_bolt", Vector2i(2, 1)), "", "a dead taunter holds no one")


func test_taunt_is_on_cooldown_for_three_of_the_knights_turns() -> void:
	var state := _taunted()
	_turn_of(state, 1)
	assert_ne(_why(state, 1, &"taunt", Vector2i(0, 0)), "", "round 2: 2 left")
