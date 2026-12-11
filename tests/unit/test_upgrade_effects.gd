extends GutTest
## The upgrades that change how a spell plays, not just its numbers. Each test gives the boss one
## upgrade (Upgrades.apply on its data) and checks the events. Units in reading order, boss first.

var _boss: UnitDef = load("res://data/units/archmage.tres")


func _up(id: String) -> UpgradeDef:
	return load("res://data/upgrades/%s.tres" % id)


func _with(rows: Array[String], ids: Array[String]) -> BattleState:
	var state := TestBattles.from_text(rows)
	var taken: Array[UpgradeDef] = []
	for id: String in ids:
		taken.append(_up(id))
	state.unit(0).def = Upgrades.apply(state.unit(0).def, taken)
	while state.active().id != 0:
		Rules.apply(state, EndTurnCommand.create(state.active().id))
	return state


func _cast(state: BattleState, ability: StringName, target: Vector2i) -> Array[BattleEvent]:
	return Rules.apply(state, CastCommand.create(0, ability, target))


func _lost(state: BattleState, id: int) -> int:
	return state.unit(id).def.max_hp - state.unit(id).hp


func test_chain_bolt_jumps_half_damage_to_a_hero_within_2() -> void:
	var state := _with(["B..R.K"], ["chain_bolt"])
	_cast(state, &"arcane_bolt", Vector2i(3, 0))
	assert_eq(_lost(state, 1), 6)
	assert_eq(_lost(state, 2), 3, "half of 6, two tiles away")


func test_chain_bolt_does_not_jump_further_than_2() -> void:
	var state := _with(["B..R..K"], ["chain_bolt"])
	_cast(state, &"arcane_bolt", Vector2i(3, 0))
	assert_eq(_lost(state, 2), 0)


func test_chain_bolt_passes_on_overcharged_damage() -> void:
	var state := _with(["B..RK"], ["chain_bolt", "overcharge"])
	_cast(state, &"arcane_bolt", Vector2i(3, 0))
	assert_eq(_lost(state, 2), 4, "half of 9, rounded down")


func test_piercing_bolt_hits_every_hero_in_the_line() -> void:
	var state := _with(["B.RK"], ["piercing_bolt"])
	_cast(state, &"arcane_bolt", Vector2i(2, 0))
	assert_eq(_lost(state, 1), 6)
	assert_eq(_lost(state, 2), 6)


func test_glacial_stuns_only_heroes_that_were_already_chilled() -> void:
	var state := _with(["BR", "K."], ["glacial"])
	state.unit(1).statuses[Status.CHILLED] = 1
	_cast(state, &"frost_nova", Vector2i(0, 0))
	assert_true(state.unit(1).statuses.has(Status.STUNNED), "the chilled Ranger is stunned")
	assert_false(state.unit(2).statuses.has(Status.STUNNED), "the Knight was only chilled by this cast")


func test_shockwave_pushes_3_and_doubles_blocked_damage() -> void:
	var state := _with(["B.R...."], ["shockwave"])
	_cast(state, &"force_wave", Vector2i(2, 0))
	assert_eq(state.unit(1).pos, Vector2i(5, 0))
	var walled := _with(["B.R#"], ["shockwave"])
	_cast(walled, &"force_wave", Vector2i(2, 0))
	assert_eq(_lost(walled, 1), 6)


func test_gravity_well_pulls_towards_the_boss() -> void:
	var state := _with(["B...R"], ["gravity_well"])
	_cast(state, &"force_wave", Vector2i(4, 0))
	assert_eq(state.unit(1).pos, Vector2i(2, 0))


func test_a_pull_stopped_by_the_boss_itself_is_blocked() -> void:
	var state := _with(["B.R"], ["gravity_well"])
	_cast(state, &"force_wave", Vector2i(2, 0))
	assert_eq(state.unit(1).pos, Vector2i(1, 0))
	assert_eq(_lost(state, 1), 3)


func test_shockwave_and_gravity_well_add_before_they_multiply() -> void:
	var state := _with(["B...R"], ["shockwave", "gravity_well"])
	_cast(state, &"force_wave", Vector2i(4, 0))
	assert_eq(state.unit(1).pos, Vector2i(1, 0), "(2 + 1) x -1: a 3-tile pull")


func test_afterimage_blasts_the_tile_the_boss_left() -> void:
	var state := _with(["B...", "R..."], ["afterimage"])
	_cast(state, &"blink", Vector2i(3, 0))
	assert_eq(_lost(state, 1), 3)


func test_arcane_ward_shields_4_each_turn_and_soaks_damage_first() -> void:
	var state := _with(["B.R"], ["arcane_ward"])
	Rules.apply(state, EndTurnCommand.create(0))
	while state.active().id != 0:
		Rules.apply(state, EndTurnCommand.create(state.active().id))
	assert_eq(state.unit(0).shield, 4)
	var events: Array[BattleEvent] = []
	Combat.damage(state.unit(0), 6, 1, events)
	assert_eq(state.unit(0).shield, 0)
	assert_eq(state.unit(0).hp, 58, "only the 2 the shield missed")


func test_soul_siphon_refunds_2_ap_per_kill() -> void:
	var state := _with(["B.R"], ["soul_siphon"])
	state.unit(1).hp = 6
	_cast(state, &"arcane_bolt", Vector2i(2, 0))
	assert_eq(state.unit(0).ap.current, 6, "6 - 2 for the Bolt + 2 back")


func test_pyromaniac_adds_2_only_to_heroes_that_were_already_burning() -> void:
	var state := _with(["B......", "....RK."], ["pyromaniac"])
	state.unit(1).statuses[Status.BURNING] = 1
	_cast(state, &"fireball", Vector2i(4, 1))
	assert_eq(_lost(state, 1), 7, "5 + 2")
	assert_eq(_lost(state, 2), 5, "the Knight only caught fire from this blast")


func test_lingering_flames_leaves_burning_ground_that_fades_after_2_boss_turns() -> void:
	var state := _with(["B.......", "........", "........"], ["lingering_flames"])
	_cast(state, &"fireball", Vector2i(4, 1))
	assert_eq(state.ground.size(), 9)
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.ground.size(), 9, "one boss turn gone, one left")
	while state.active().id != 0:
		Rules.apply(state, EndTurnCommand.create(state.active().id))
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.ground.size(), 0)


func test_burning_ground_catches_a_hero_that_starts_its_turn_there() -> void:
	var state := _with(["B.......", "....R..."], ["lingering_flames"])
	state.unit(1).hp = 16
	_cast(state, &"fireball", Vector2i(1, 1))  # the Ranger stands outside the blast
	state.unit(1).pos = Vector2i(1, 1)  # ...until it walks into the flames
	Rules.apply(state, EndTurnCommand.create(0))
	assert_true(state.unit(1).statuses.has(Status.BURNING))
	assert_eq(_lost(state, 1), 2, "and burns at once")


func test_walking_through_burning_ground_sets_a_hero_alight() -> void:
	var state := _with(["B......", ".......", "......R"], ["lingering_flames"])
	_cast(state, &"fireball", Vector2i(3, 1))
	Rules.apply(state, EndTurnCommand.create(0))
	var path: Array[Vector2i] = [Vector2i(5, 1), Vector2i(4, 1)]
	Rules.apply(state, MoveCommand.create(1, path))
	assert_true(state.unit(1).statuses.has(Status.BURNING))


func test_offers_lean_towards_a_build_with_two_pieces_owned() -> void:
	var run_def: RunDef = load("res://data/runs/mvp_run.tres")
	var boss: UnitDef = _boss
	var leaning: int = 0
	var neutral: int = 0
	for seed_value: int in 300:
		var built := Run.new(run_def, boss, seed_value)
		built.take(_up("wide_blast"))
		built.take(_up("ignite"))
		var mixed := Run.new(run_def, boss, seed_value)
		mixed.take(_up("deep_reserves"))
		mixed.take(_up("vitality"))
		leaning += 1 if built.offer().has(_up("pyromaniac")) else 0
		neutral += 1 if mixed.offer().has(_up("pyromaniac")) else 0
	assert_gt(leaning, neutral + 30, "Pyromaniac shows up clearly more often (%d vs %d)" % [leaning, neutral])


func test_the_shared_data_is_never_changed_by_behaviour_upgrades() -> void:
	var boss: UnitDef = _boss
	var all: Array[UpgradeDef] = []
	for id: String in ["chain_bolt", "piercing_bolt", "glacial", "shockwave", "afterimage", "pyromaniac"]:
		all.append(_up(id))
	Upgrades.apply(boss, all)
	for ability: AbilityDef in boss.abilities:
		if ability.id == &"arcane_bolt":
			assert_eq(ability.shape, AbilityDef.Shape.UNIT)
			assert_eq(ability.effects.size(), 1)
		if ability.id == &"force_wave":
			assert_eq(ability.effects[0].amount, 2)
