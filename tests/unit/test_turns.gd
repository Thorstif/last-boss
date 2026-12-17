extends GutTest
## Turn order and ending turns. From the design: individual turns in initiative order, fixed
## for the encounter, ties broken by a seeded roll, the fight opening on the boss's turn; unspent
## boss AP banks (cap 2), heroes' does not.

const ROOM: BoardDef = preload("res://data/boards/boss_room.tres")
const ARCHMAGE: UnitDef = preload("res://data/units/archmage.tres")
const KNIGHT: UnitDef = preload("res://data/units/knight.tres")
const RANGER: UnitDef = preload("res://data/units/ranger.tres")
const CLERIC: UnitDef = preload("res://data/units/cleric.tres")


func _unit(id: int, initiative: int, team: int = Team.HERO) -> UnitState:
	var def := UnitDef.new()
	def.initiative = initiative
	def.max_hp = 10
	return UnitState.new(id, def, team)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


# --- order -------------------------------------------------------------------------


func test_order_is_highest_initiative_first() -> void:
	var units: Array[UnitState] = [_unit(0, 12), _unit(1, 10), _unit(2, 14), _unit(3, 8)]
	assert_eq(Turns.build_order(units, _rng(1)), [2, 0, 1, 3] as Array[int])


func test_tied_initiative_is_broken_by_the_seed_and_repeats() -> void:
	var units: Array[UnitState] = [_unit(0, 10), _unit(1, 10), _unit(2, 10), _unit(3, 10)]
	var first: Array[int] = Turns.build_order(units, _rng(7))
	assert_eq(Turns.build_order(units, _rng(7)), first, "same seed, same order")
	var orders: Dictionary = {}
	for seed_value: int in 40:
		orders[Turns.build_order(units, _rng(seed_value))] = true
	assert_gt(orders.size(), 1, "different seeds give different orders")


func test_a_tie_never_beats_a_higher_initiative() -> void:
	var units: Array[UnitState] = [_unit(0, 10), _unit(1, 14), _unit(2, 10)]
	for seed_value: int in 20:
		assert_eq(Turns.build_order(units, _rng(seed_value))[0], 1)


func test_the_encounter_setup_orders_the_party_and_boss() -> void:
	var board: BoardDef = ROOM
	var boss: UnitDef = ARCHMAGE
	var heroes: Array[UnitDef] = [
		KNIGHT, RANGER,
		CLERIC,
	]
	var state := BattleSetup.encounter(board, boss, heroes, _rng(1))
	var names: Array[String] = []
	for id: int in state.turn_order:
		names.append(state.unit(id).def.display_name)
	assert_eq(names, ["Ranger", "Evil Archmage", "Knight", "Cleric"] as Array[String])
	assert_eq(state.active().team, Team.BOSS, "but the fight opens on the boss's turn")
	for unit: UnitState in state.units:
		assert_eq(board.tile_at(unit.pos), BoardDef.Tile.FLOOR, "%s stands on floor" % unit.def.display_name)
	assert_eq(state.units.size(), 4)
	assert_eq(state.unit(1).pos, Vector2i(3, 8), "heroes in a centred row")
	assert_eq(state.unit(3).pos, Vector2i(5, 8))


func test_heroes_quicker_than_the_boss_first_act_in_round_2_and_then_in_initiative_order() -> void:
	var board: BoardDef = ROOM
	var heroes: Array[UnitDef] = [KNIGHT, RANGER]
	var state := BattleSetup.encounter(board, ARCHMAGE, heroes, _rng(1))
	var events: Array[BattleEvent] = Rules.begin(state)
	var turns: Array[String] = []
	for _turn: int in 6:
		turns.append("%d:%s" % [state.round_number, state.active().def.display_name])
		Turns.end_turn(state, events)
	assert_eq(turns, ["1:Evil Archmage", "1:Knight", "2:Ranger", "2:Evil Archmage", "2:Knight", "3:Ranger"]
		as Array[String], "round 1 opens on the boss; the Ranger, quicker, waits for round 2")


# --- ending a turn -----------------------------------------------------------------


func _party() -> BattleState:
	return TestBattles.from_text([
		"#####",
		"#B.H#",
		"#...#",
		"#####",
	])


func test_ending_a_turn_passes_to_the_next_unit_and_gives_it_its_ap() -> void:
	var state := _party()
	var events := Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.active().id, 1)
	assert_eq(state.unit(1).ap.current, 4)
	assert_eq(events[0].kind, BattleEvent.Kind.TURN_ENDED)
	assert_eq(events[0].unit_id, 0)
	assert_eq(events[1].kind, BattleEvent.Kind.TURN_STARTED)
	assert_eq(events[1].unit_id, 1)
	assert_eq(events[1].result, 4, "AP at the start of that turn")


func test_passing_the_last_unit_starts_a_new_round() -> void:
	var state := _party()
	assert_eq(state.round_number, 1)
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.round_number, 1)
	var events := Rules.apply(state, EndTurnCommand.create(1))
	assert_eq(state.round_number, 2)
	assert_eq(state.active().id, 0)
	assert_eq(events[1].amount, 2, "the new turn reports its round")


func test_the_boss_banks_up_to_two_unspent_ap_into_its_next_turn() -> void:
	var state := _party()
	state.unit(0).ap.spend(2)  # 4 left
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.unit(0).ap.banked, 2, "banking is capped at 2")
	Rules.apply(state, EndTurnCommand.create(1))
	assert_eq(state.unit(0).ap.current, 8, "6 + 2 banked")


func test_a_hero_banks_nothing() -> void:
	var state := _party()
	Rules.apply(state, EndTurnCommand.create(0))
	Rules.apply(state, EndTurnCommand.create(1))
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.unit(1).ap.current, 4, "heroes start every turn on 4")


func test_unused_move_pool_does_not_carry_over() -> void:
	var state := _party()
	Rules.apply(state, MoveCommand.create(0, [Vector2i(2, 1)] as Array[Vector2i]))
	assert_eq(state.unit(0).ap.move_pool, 1)
	Rules.apply(state, EndTurnCommand.create(0))
	Rules.apply(state, EndTurnCommand.create(1))
	assert_eq(state.unit(0).ap.move_pool, 0)


func test_dead_units_are_skipped() -> void:
	var state := TestBattles.from_text(["B.H.H"])
	state.unit(1).hp = 0
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.active().id, 2, "the dead hero's turn is skipped")


func test_only_the_active_unit_can_end_the_turn() -> void:
	var state := _party()
	assert_string_contains(Rules.illegal_reason(state, EndTurnCommand.create(1)), "not this unit's turn")
	assert_ne(Rules.illegal_reason(state, EndTurnCommand.create(42)), "")
	assert_eq(Rules.illegal_reason(state, EndTurnCommand.create(0)), "")


func test_preview_of_ending_a_turn_changes_nothing() -> void:
	var state := _party()
	Rules.preview(state, EndTurnCommand.create(0))
	assert_eq(state.active().id, 0)
	assert_eq(state.round_number, 1)
