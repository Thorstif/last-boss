extends GutTest
## The two anti-degenerate rules: Resolve (heroes hit harder from round 7) and one-turn immunity
## to a control status right after it wears off.


func _turn_of(state: BattleState, id: int) -> void:
	while state.active().id != id:
		Rules.apply(state, EndTurnCommand.create(state.active().id))


func test_resolve_starts_at_round_7_and_grows_each_round() -> void:
	var state := TestBattles.from_text(["B.K"])
	for round_number: int in [1, 6, 7, 8, 10]:
		state.round_number = round_number
		assert_eq(Combat.resolve_bonus(state), maxi(0, round_number - 6), "round %d" % round_number)


func test_heroes_hit_harder_under_resolve_but_the_boss_does_not() -> void:
	var state := TestBattles.from_text(["BK....R"])
	state.round_number = 8
	_turn_of(state, 1)
	var before: int = state.unit(0).hp
	Rules.apply(state, CastCommand.create(1, &"strike", Vector2i(0, 0)))
	var knight_hit: int = before - state.unit(0).hp
	state.round_number = 1
	var calm := TestBattles.from_text(["BK....R"])
	_turn_of(calm, 1)
	Rules.apply(calm, CastCommand.create(1, &"strike", Vector2i(0, 0)))
	assert_eq(knight_hit, (60 - calm.unit(0).hp) + 2, "+2 in round 8")
	var boss_side := TestBattles.from_text(["B....R"])
	boss_side.round_number = 9
	Rules.apply(boss_side, CastCommand.create(0, &"arcane_bolt", Vector2i(5, 0)))
	assert_eq(boss_side.unit(1).def.max_hp - boss_side.unit(1).hp, 6, "the boss gets no Resolve")


func test_a_taunt_cannot_be_renewed_on_the_turn_after_it_ends() -> void:
	var state := TestBattles.from_text(["B.KK"])
	_turn_of(state, 1)
	Rules.apply(state, CastCommand.create(1, &"taunt", Vector2i(0, 0)))
	_turn_of(state, 0)
	assert_true(state.unit(0).statuses.has(Status.TAUNTED))
	Rules.apply(state, EndTurnCommand.create(0))  # Taunt wears off as the boss's turn ends
	assert_false(state.unit(0).statuses.has(Status.TAUNTED))
	_turn_of(state, 2)
	var events: Array[BattleEvent] = Rules.apply(state, CastCommand.create(2, &"taunt", Vector2i(0, 0)))
	assert_false(state.unit(0).statuses.has(Status.TAUNTED), "the second Knight's Taunt is resisted")
	assert_true(events.any(func(e: BattleEvent) -> bool: return e.kind == BattleEvent.Kind.STATUS_RESISTED))
	_turn_of(state, 0)
	Rules.apply(state, EndTurnCommand.create(0))  # the immune turn passes
	_turn_of(state, 1)
	state.unit(1).cooldowns.clear()
	Rules.apply(state, CastCommand.create(1, &"taunt", Vector2i(0, 0)))
	assert_true(state.unit(0).statuses.has(Status.TAUNTED), "a turn later it lands again")


func test_immunity_covers_only_the_status_that_ended() -> void:
	var unit := UnitState.new(5, load("res://data/units/knight.tres"), Team.HERO, Vector2i.ZERO)
	unit.immune[Status.STUNNED] = 1
	var events: Array[BattleEvent] = []
	Combat.apply_status(unit, Status.STUNNED, 1, 0, events)
	Combat.apply_status(unit, Status.ROOTED, 1, 0, events)
	Combat.apply_status(unit, Status.CHILLED, 1, 0, events)
	assert_false(unit.statuses.has(Status.STUNNED))
	assert_true(unit.statuses.has(Status.ROOTED))
	assert_true(unit.statuses.has(Status.CHILLED), "Chilled is not a control status")


func test_immunity_is_copied_with_the_state() -> void:
	var state := TestBattles.from_text(["B.K"])
	state.unit(0).immune[Status.TAUNTED] = 1
	var copy: BattleState = state.clone()
	copy.unit(0).immune.clear()
	assert_true(state.unit(0).immune.has(Status.TAUNTED))


func test_deep_reserves_costs_carried_health_too() -> void:
	var run := Run.new(load("res://data/runs/mvp_run.tres"), load("res://data/units/archmage.tres"), 1)
	run.take(load("res://data/upgrades/deep_reserves.tres"))
	assert_eq(run.boss_hp, 50)


func test_the_ai_never_tries_an_illegal_cast_such_as_a_rooted_blink() -> void:
	var state := TestBattles.from_text(["........", "...B....", "........", "..KK...."])
	state.unit(0).def = AutoBattle.scripted_boss(state.unit(0).def)
	_turn_of(state, 0)
	state.unit(0).statuses[Status.ROOTED] = 1
	var commands: Array[Command] = HeroAI.decide(state, Streams.make(1, "t"))
	for command: Command in commands:
		assert_eq(Rules.illegal_reason(state, command), "", "%s" % command.to_dict())
