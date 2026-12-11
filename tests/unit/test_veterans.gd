extends GutTest
## Veteran traits (encounter 6), shields, and the Taunt reach rule. Units in reading order.


func _trait(id: String) -> UpgradeDef:
	return load("res://data/traits/%s.tres" % id)


func _turn_of(state: BattleState, id: int) -> void:
	while state.active().id != id:
		Rules.apply(state, EndTurnCommand.create(state.active().id))


func _veteran(state: BattleState, id: int, trait_id: String) -> void:
	state.unit(id).def = Upgrades.apply(state.unit(id).def, [_trait(trait_id)])


func test_shield_wall_knight_starts_each_turn_with_3_shield() -> void:
	var state := TestBattles.from_text(["B.K"])
	_veteran(state, 1, "shield_wall")
	_turn_of(state, 1)
	assert_eq(state.unit(1).shield, 3)
	var events: Array[BattleEvent] = []
	Combat.damage(state.unit(1), 2, 0, events)
	assert_eq(state.unit(1).hp, 30, "fully soaked")
	_turn_of(state, 0)
	_turn_of(state, 1)
	assert_eq(state.unit(1).shield, 3, "topped back up, never stacked")


func test_longbow_ranger_shoots_from_7() -> void:
	var state := TestBattles.from_text(["B......R"])
	_veteran(state, 1, "longbow")
	_turn_of(state, 1)
	assert_eq(Rules.illegal_reason(state, CastCommand.create(1, &"shot", Vector2i(0, 0))), "")


func test_cleanse_mend_also_puts_out_burning() -> void:
	var state := TestBattles.from_text(["B....", "..K.C"])
	_veteran(state, 2, "cleanse")
	state.unit(1).hp = 20
	state.unit(1).statuses[Status.BURNING] = 2
	_turn_of(state, 2)
	Rules.apply(state, CastCommand.create(2, &"mend", Vector2i(2, 1)))
	assert_false(state.unit(1).statuses.has(Status.BURNING))


func test_a_run_names_each_veterans_trait_and_leaves_shared_data_alone() -> void:
	var run_def: RunDef = load("res://data/runs/mvp_run.tres")
	var run := Run.new(run_def, load("res://data/units/archmage.tres"), 3)
	run.index = 5
	var names: Array[String] = []
	for hero: UnitDef in run.veterans():
		names.append(hero.trait_name)
	assert_true(names.has("Shield Wall"))
	assert_true(names.has("Cleanse"))
	var plain: UnitDef = load("res://data/units/knight.tres")
	assert_eq(plain.trait_name, "")
	assert_eq(plain.shield_per_turn, 0)


func test_a_taunter_out_of_reach_frees_the_boss() -> void:
	var state := TestBattles.from_text(["B.K.....", "........", "..R....."])
	_turn_of(state, 1)
	Rules.apply(state, CastCommand.create(1, &"taunt", Vector2i(0, 0)))
	_turn_of(state, 0)
	state.unit(1).pos = Vector2i(7, 0)  # the Knight is now 7 away, past Bolt's range of 6
	assert_eq(Rules.illegal_reason(state, CastCommand.create(0, &"arcane_bolt", Vector2i(2, 2))), "")


func test_a_taunter_in_reach_still_binds_the_boss() -> void:
	var state := TestBattles.from_text(["B.K.....", "........", "..R....."])
	_turn_of(state, 1)
	Rules.apply(state, CastCommand.create(1, &"taunt", Vector2i(0, 0)))
	_turn_of(state, 0)
	assert_ne(Rules.illegal_reason(state, CastCommand.create(0, &"arcane_bolt", Vector2i(2, 2))), "")


func test_ai_heroes_avoid_ending_on_burning_ground() -> void:
	var state := TestBattles.from_text(["B.......", "........", "........", "....K..."])
	for x: int in range(2, 7):
		var ground := GroundEffect.new()
		ground.status = Status.BURNING
		ground.duration = 2
		ground.turns_left = 2
		ground.source_id = 0
		state.ground[Vector2i(x, 2)] = ground
	_turn_of(state, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	HeroAI.play_turn(state, rng)
	assert_false(state.ground.has(state.unit(1).pos), "the Knight did not stop in the fire")
