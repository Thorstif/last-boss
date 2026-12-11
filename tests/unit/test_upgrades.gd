extends GutTest
## Upgrades: stat changes applied to a copy of the boss's data, the 2-slots-per-ability rule, and
## the seeded offer of 3. Base data must never change.

var _board: BoardDef = load("res://data/boards/boss_room.tres")
var _boss: UnitDef = load("res://data/units/archmage.tres")
var _run_def: RunDef = load("res://data/runs/mvp_run.tres")


func _up(id: String) -> UpgradeDef:
	return load("res://data/upgrades/%s.tres" % id)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _with(ids: Array[String]) -> UnitDef:
	var taken: Array[UpgradeDef] = []
	for id: String in ids:
		taken.append(_up(id))
	return Upgrades.apply(_boss, taken)


func _ability(def: UnitDef, id: StringName) -> AbilityDef:
	for ability: AbilityDef in def.abilities:
		if ability.id == id:
			return ability
	return null


func test_wide_blast_makes_fireball_radius_2() -> void:
	assert_eq(_ability(_with(["wide_blast"]), &"fireball").radius, 2)


func test_quick_blink_cuts_the_cooldown_to_1() -> void:
	assert_eq(_ability(_with(["quick_blink"]), &"blink").cooldown, 1)


func test_overcharge_adds_3_damage_and_1_ap_to_bolt() -> void:
	var bolt := _ability(_with(["overcharge"]), &"arcane_bolt")
	assert_eq(bolt.ap_cost, 3)
	assert_eq(bolt.effects[0].amount, 9)


func test_ignite_makes_burning_last_4_turns() -> void:
	var fireball := _ability(_with(["ignite"]), &"fireball")
	assert_eq(fireball.effects[1].duration, 4)
	assert_eq(fireball.effects[0].amount, 5, "damage untouched")


func test_permafrost_widens_nova_and_lengthens_chill() -> void:
	var nova := _ability(_with(["permafrost"]), &"frost_nova")
	assert_eq(nova.radius, 2)
	assert_eq(nova.effects[1].duration, 2)


func test_the_passives_change_the_boss_itself() -> void:
	var def := _with(["deep_reserves", "vitality"])
	assert_eq(def.ap_per_turn, 7)
	assert_eq(def.max_hp, 75)


func test_two_upgrades_on_one_ability_stack() -> void:
	var fireball := _ability(_with(["wide_blast", "ignite"]), &"fireball")
	assert_eq(fireball.radius, 2)
	assert_eq(fireball.effects[1].duration, 4)


func test_applying_upgrades_never_changes_the_shared_base_data() -> void:
	_with(["wide_blast", "ignite", "overcharge", "permafrost", "quick_blink", "deep_reserves", "vitality"])
	assert_eq(_ability(_boss, &"fireball").radius, 1)
	assert_eq(_ability(_boss, &"fireball").effects[1].duration, 2)
	assert_eq(_ability(_boss, &"arcane_bolt").ap_cost, 2)
	assert_eq(_ability(_boss, &"arcane_bolt").effects[0].amount, 6)
	assert_eq(_ability(_boss, &"frost_nova").radius, 1)
	assert_eq(_ability(_boss, &"blink").cooldown, 2)
	assert_eq(_boss.ap_per_turn, 6)
	assert_eq(_boss.max_hp, 60)


func test_cost_never_drops_under_1_and_cooldown_never_below_0() -> void:
	var cheap := UpgradeDef.new()
	var change := StatChange.new()
	change.ability_id = &"blink"
	change.stat = StatChange.Stat.AP_COST
	change.amount = -9
	var chill := StatChange.new()
	chill.ability_id = &"blink"
	chill.stat = StatChange.Stat.COOLDOWN
	chill.amount = -9
	cheap.changes = [change, chill]
	var def := Upgrades.apply(_boss, [cheap] as Array[UpgradeDef])
	assert_eq(_ability(def, &"blink").ap_cost, 1)
	assert_eq(_ability(def, &"blink").cooldown, 0)


func test_an_upgraded_spell_really_works_differently_in_battle() -> void:
	var run := Run.new(_run_def, _boss, _rng(1))
	run.take(_up("wide_blast"))
	var state := run.new_battle(_board, _boss, _rng(1))
	state.unit(0).pos = Vector2i(5, 4)
	state.unit(1).pos = Vector2i(5, 9)
	state.unit(2).pos = Vector2i(6, 8)
	Rules.begin(state)
	while state.active().id != 0:
		Rules.apply(state, EndTurnCommand.create(state.active().id))
	Rules.apply(state, CastCommand.create(0, &"fireball", Vector2i(5, 7)))
	assert_eq(state.unit(1).hp, 25, "two tiles from the target is now inside the blast")
	assert_eq(state.unit(2).hp, 11, "and so is one tile away")


# --- slots and offers ----------------------------------------------------------------


func test_an_ability_holds_at_most_two_modifiers() -> void:
	var owned: Array[UpgradeDef] = [_up("wide_blast"), _up("ignite")]
	var third := UpgradeDef.new()
	third.attaches_to = &"fireball"
	assert_false(Upgrades.can_take(third, owned), "a third fireball modifier is refused")
	assert_true(Upgrades.can_take(_up("quick_blink"), owned), "other abilities are unaffected")


func test_passives_are_unlimited_and_nothing_is_taken_twice() -> void:
	var owned: Array[UpgradeDef] = [_up("deep_reserves")]
	assert_true(Upgrades.can_take(_up("vitality"), owned))
	assert_false(Upgrades.can_take(_up("deep_reserves"), owned))


func test_an_offer_is_three_distinct_takeable_upgrades() -> void:
	for seed_value: int in 20:
		var run := Run.new(_run_def, _boss, _rng(seed_value))
		var offer := run.offer(_rng(seed_value))
		assert_eq(offer.size(), 3)
		var ids: Dictionary = {}
		for upgrade: UpgradeDef in offer:
			ids[upgrade.id] = true
		assert_eq(ids.size(), 3, "no repeats in one offer")


func test_the_same_seed_makes_the_same_offer_and_seeds_differ() -> void:
	var seen: Dictionary = {}
	for seed_value: int in 20:
		var run := Run.new(_run_def, _boss, _rng(0))
		var one := run.offer(_rng(seed_value))
		var two := run.offer(_rng(seed_value))
		var names: PackedStringArray = []
		for index: int in 3:
			assert_eq(one[index].id, two[index].id)
			names.append(String(one[index].id))
		seen[",".join(names)] = true
	assert_gt(seen.size(), 1)


func test_an_offer_skips_owned_upgrades_and_full_slots() -> void:
	var run := Run.new(_run_def, _boss, _rng(1))
	run.take(_up("wide_blast"))
	run.take(_up("ignite"))
	for seed_value: int in 30:
		for upgrade: UpgradeDef in run.offer(_rng(seed_value)):
			assert_ne(upgrade.attaches_to, &"fireball", "fireball is full")
			assert_ne(upgrade.id, &"wide_blast")


func test_the_offer_shrinks_when_the_pool_runs_dry() -> void:
	var run := Run.new(_run_def, _boss, _rng(1))
	for upgrade: UpgradeDef in _run_def.upgrade_pool:
		if Upgrades.can_take(upgrade, run.upgrades):
			run.take(upgrade)
	assert_eq(run.offer(_rng(1)).size(), 0, "nothing left to offer")


func test_vitality_raises_the_carried_health_by_the_same_amount() -> void:
	var run := Run.new(_run_def, _boss, _rng(1))
	run.boss_hp = 30
	run.take(_up("vitality"))
	assert_eq(run.boss_hp, 45)
	assert_eq(run.new_battle(_board, _boss, _rng(1)).unit(0).def.max_hp, 75)


func test_upgrades_carry_into_every_later_battle() -> void:
	var run := Run.new(_run_def, _boss, _rng(1))
	run.take(_up("deep_reserves"))
	var state := run.new_battle(_board, _boss, _rng(1))
	assert_eq(state.unit(0).def.ap_per_turn, 7)
	assert_eq(_boss.ap_per_turn, 6, "the shared definition is intact")
