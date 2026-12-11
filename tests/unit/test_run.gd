extends GutTest
## A run: six authored slots, the seed draws a party for each, the boss's health carries over and
## it heals 30% of its maximum after each win. Boss: Archmage, 60 health.

var _board: BoardDef = load("res://data/boards/boss_room.tres")
var _boss: UnitDef = load("res://data/units/archmage.tres")
var _run_def: RunDef = load("res://data/runs/mvp_run.tres")


func _names(heroes: Array[UnitDef]) -> String:
	var names: PackedStringArray = []
	for hero: UnitDef in heroes:
		names.append(String(hero.id))
	return "+".join(names)


## Plays the current encounter out as a boss win with the boss left at `hp`.
func _win(run: Run, hp: int) -> Run.Outcome:
	var state := run.new_battle(_board, _boss)
	for unit: UnitState in state.living(Team.HERO):
		unit.hp = 0
	state.unit(0).hp = hp
	return run.record_result(state)


func test_the_run_has_six_encounters_and_the_first_is_always_knight_and_ranger() -> void:
	for seed_value: int in 30:
		var run := Run.new(_run_def, _boss, seed_value)
		assert_eq(run.encounter_count(), 6)
		assert_eq(_names(run.party()), "knight+ranger", "seed %d" % seed_value)


func test_the_last_encounter_is_four_veterans_each_with_a_trait() -> void:
	for seed_value: int in 30:
		var run := Run.new(_run_def, _boss, seed_value)
		run.index = 5
		var heroes: Array[UnitDef] = run.veterans()
		assert_eq(heroes.size(), 4)
		for hero: UnitDef in heroes:
			assert_ne(hero.trait_name, "", "%s is a veteran" % hero.id)


func test_the_same_seed_draws_the_same_run_and_other_seeds_differ() -> void:
	var drawn: Dictionary = {}
	for seed_value: int in 30:
		var one := Run.new(_run_def, _boss, seed_value)
		var two := Run.new(_run_def, _boss, seed_value)
		var line: PackedStringArray = []
		for slot: int in 6:
			one.index = slot
			two.index = slot
			assert_eq(_names(one.party()), _names(two.party()), "seed %d slot %d" % [seed_value, slot])
			line.append(_names(one.party()))
		drawn[",".join(line)] = true
	assert_gt(drawn.size(), 1, "the seed changes which parties appear")


func test_every_drawn_party_is_one_of_the_authored_compositions() -> void:
	for seed_value: int in 20:
		var run := Run.new(_run_def, _boss, seed_value)
		for slot: int in 6:
			run.index = slot
			var allowed: Array[String] = []
			for composition: PartyDef in _run_def.slots[slot].compositions:
				allowed.append(_names(composition.heroes))
			assert_true(allowed.has(_names(run.party())), "seed %d slot %d" % [seed_value, slot])


func test_a_fresh_run_starts_the_boss_at_full_health() -> void:
	var run := Run.new(_run_def, _boss, 1)
	assert_eq(run.boss_hp, 60)
	assert_eq(run.new_battle(_board, _boss).unit(0).hp, 60)


func test_a_win_carries_health_forward_and_heals_30_percent() -> void:
	var run := Run.new(_run_def, _boss, 1)
	assert_eq(_win(run, 20), Run.Outcome.CONTINUE)
	assert_eq(run.boss_hp, 38, "20 + 18 (30% of 60)")
	assert_eq(run.index, 1)
	assert_eq(run.new_battle(_board, _boss).unit(0).hp, 38, "the next fight starts there")


func test_the_heal_never_goes_past_the_maximum() -> void:
	var run := Run.new(_run_def, _boss, 1)
	_win(run, 55)
	assert_eq(run.boss_hp, 60)


func test_a_flawless_win_banks_nothing_but_a_costly_one_is_remembered() -> void:
	var clean := Run.new(_run_def, _boss, 1)
	_win(clean, 60)
	var messy := Run.new(_run_def, _boss, 1)
	_win(messy, 10)
	assert_eq(clean.boss_hp, 60)
	assert_eq(messy.boss_hp, 28)


func test_the_heal_share_is_data() -> void:
	var generous: RunDef = _run_def.duplicate()
	generous.heal_fraction = 0.5
	var run := Run.new(generous, _boss, 1)
	_win(run, 10)
	assert_eq(run.boss_hp, 40, "10 + 30")


func test_winning_the_last_encounter_wins_the_run() -> void:
	var run := Run.new(_run_def, _boss, 1)
	for _slot: int in 5:
		assert_eq(_win(run, 60), Run.Outcome.CONTINUE)
	assert_eq(run.index, 5)
	assert_eq(_win(run, 40), Run.Outcome.RUN_WON)


func test_the_boss_dying_loses_the_run() -> void:
	var run := Run.new(_run_def, _boss, 1)
	var state := run.new_battle(_board, _boss)
	state.unit(0).hp = 0
	assert_eq(run.record_result(state), Run.Outcome.RUN_LOST)
	assert_eq(run.index, 0, "no progress is made")


func test_a_party_override_stages_a_different_fight_with_the_same_boss_health() -> void:
	var run := Run.new(_run_def, _boss, 1)
	run.boss_hp = 33
	var trinity: Array[UnitDef] = [
		load("res://data/units/knight.tres"), load("res://data/units/ranger.tres"),
		load("res://data/units/cleric.tres"),
	]
	var state := run.new_battle(_board, _boss, trinity)
	assert_eq(state.living(Team.HERO).size(), 3)
	assert_eq(state.unit(0).hp, 33)


func test_slots_follow_the_design_table() -> void:
	var expected: Array = [
		["knight+ranger"], ["ranger+ranger", "knight+cleric"], ["knight+ranger+cleric"],
		["knight+knight+cleric", "ranger+ranger+cleric"], ["knight+ranger+ranger+cleric"],
	]
	for slot: int in expected.size():
		var names: Array = []
		for composition: PartyDef in _run_def.slots[slot].compositions:
			names.append(_names(composition.heroes))
		assert_eq(names, expected[slot], "slot %d" % (slot + 1))


func test_streams_are_repeatable_and_independent() -> void:
	assert_eq(Streams.make(7, "offers/0").randi(), Streams.make(7, "offers/0").randi())
	assert_ne(Streams.make(7, "offers/0").randi(), Streams.make(7, "ai/0").randi())
	var run := Run.new(_run_def, _boss, 7)
	var before: Array[UpgradeDef] = run.offer()
	run.stream("ai").randi()  # drawing AI noise must not move the offers
	assert_eq(run.offer(), before)
