extends GutTest
## Hero AI: utility scoring on copies of the battle state. Units are numbered in reading order
## with the boss first (0). A turn is played by advancing to the hero and calling play_turn.


func _rng(seed_value: int = 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _turn_of(state: BattleState, id: int) -> void:
	while state.active().id != id:
		Rules.apply(state, EndTurnCommand.create(state.active().id))


func _play(state: BattleState, id: int, seed_value: int = 1) -> Array[BattleEvent]:
	_turn_of(state, id)
	return HeroAI.play_turn(state, _rng(seed_value))


func _of_kind(events: Array[BattleEvent], kind: BattleEvent.Kind) -> Array[BattleEvent]:
	var found: Array[BattleEvent] = []
	for event: BattleEvent in events:
		if event.kind == kind:
			found.append(event)
	return found


# --- the cleric ---------------------------------------------------------------------


func test_given_this_board_the_healer_heals_the_lowest_ally() -> void:
	var state := TestBattles.from_text([
		"B.......",
		"........",
		"........",
		"........",
		".K.R.C..",
	])
	state.unit(1).hp = 20  # Knight 20/30
	state.unit(2).hp = 4   # Ranger 4/16
	var events := _play(state, 3)
	var heals := _of_kind(events, BattleEvent.Kind.HEAL)
	assert_gt(heals.size(), 0, "the Cleric healed someone")
	assert_eq(heals[0].unit_id, 2, "the Ranger, who is lowest")
	assert_gte(state.unit(2).hp, 10, "at least one Mend of 6 on top of 4")


func test_the_healer_prefers_who_needs_it_most_not_just_anyone() -> void:
	var state := TestBattles.from_text([
		"B.......",
		"........",
		"........",
		"........",
		".K.R.C..",
	])
	state.unit(1).hp = 29  # barely scratched
	state.unit(2).hp = 9   # Ranger missing 7
	var heals := _of_kind(_play(state, 3), BattleEvent.Kind.HEAL)
	assert_eq(heals[0].unit_id, 2)
	assert_eq(heals[0].amount, 6)


func test_a_healer_with_nobody_hurt_does_not_waste_ap_on_mend() -> void:
	var state := TestBattles.from_text([
		"B....C..",
		"........",
		".K.R....",
	])
	var events := _play(state, 3)
	assert_eq(_of_kind(events, BattleEvent.Kind.HEAL).size(), 0)


func test_the_healer_smites_when_nobody_needs_healing() -> void:
	var state := TestBattles.from_text([
		"B...C...",
		"........",
		".K.R....",
	])
	_play(state, 3)
	assert_lt(state.unit(0).hp, 60, "it attacked the boss")


# --- the ranger ---------------------------------------------------------------------


func test_the_ranger_shoots_the_boss_twice_with_4_ap() -> void:
	var state := TestBattles.from_text([
		"B....R",
		"......",
	])
	_turn_of(state, 1)
	state.unit(1).cooldowns[&"aimed_shot"] = 3  # Aimed Shot is covered in test_hero_windup_ai
	HeroAI.play_turn(state, _rng())
	assert_eq(state.unit(0).hp, 54, "two Shots of 3, no need to move")


func test_the_ranger_backs_off_from_the_boss() -> void:
	var state := TestBattles.from_text([
		"BR.......",
		"#########",
	])
	_play(state, 1)
	assert_gt(Grid.distance(state.unit(1).pos, state.unit(0).pos), 2)


# --- the knight ---------------------------------------------------------------------


func test_the_knight_closes_in_and_strikes() -> void:
	# 4 AP: 2 steps, then a 2 AP strike.
	var state := TestBattles.from_text([
		"B..K",
		"....",
	])
	_play(state, 1)
	assert_eq(Grid.distance(state.unit(1).pos, state.unit(0).pos), 1, "next to the boss")
	assert_eq(state.unit(0).hp, 57, "and struck once")


func test_the_knight_advances_when_it_cannot_reach_the_boss_yet() -> void:
	var state := TestBattles.from_text([
		"B.........K",
		"...........",
	])
	_play(state, 1)
	assert_lt(Grid.distance(state.unit(1).pos, state.unit(0).pos), 10)
	assert_eq(state.unit(0).hp, 60, "no strike yet")


func test_the_knight_steps_in_front_of_a_weak_ally() -> void:
	var state := TestBattles.from_text([
		"B.........",
		"..........",
		".........R",
		".........K",
	])
	state.unit(2).hp = 3
	var knight_start := state.unit(1).pos
	_play(state, 1)
	assert_ne(state.unit(1).pos, knight_start, "it moved")


# --- general behaviour ----------------------------------------------------------------


func test_a_hero_with_no_profile_just_ends_its_turn() -> void:
	var state := TestBattles.from_text(["B..H"])
	_turn_of(state, 1)
	assert_eq(HeroAI.decide(state, _rng()).size(), 0)
	HeroAI.play_turn(state, _rng())
	assert_eq(state.active().id, 0)


func test_playing_a_turn_passes_play_to_the_next_unit() -> void:
	var state := TestBattles.from_text(["B...R"])
	_play(state, 1)
	assert_eq(state.active().id, 0)
	assert_eq(state.round_number, 2)


func test_deciding_never_changes_the_state() -> void:
	var state := TestBattles.from_text([
		"B...K",
		"...R.",
	])
	_turn_of(state, 1)
	var before_pos := state.unit(1).pos
	var before_ap := state.unit(1).ap.current
	HeroAI.decide(state, _rng())
	assert_eq(state.unit(1).pos, before_pos)
	assert_eq(state.unit(1).ap.current, before_ap)
	assert_eq(state.unit(0).hp, 60)


func test_the_same_seed_plays_the_same_turn() -> void:
	var one := TestBattles.from_text(["B...K", "...R."])
	var two := TestBattles.from_text(["B...K", "...R."])
	var first := _play(one, 1, 7)
	var second := _play(two, 1, 7)
	assert_eq(first.size(), second.size())
	for index: int in first.size():
		assert_eq(first[index].kind, second[index].kind)
		assert_eq(first[index].unit_id, second[index].unit_id)
		assert_eq(first[index].tiles, second[index].tiles)
		assert_eq(first[index].amount, second[index].amount)


func test_a_full_battle_against_a_passive_boss_is_always_legal_and_ends() -> void:
	var board: BoardDef = load("res://data/boards/boss_room.tres")
	var boss: UnitDef = load("res://data/units/archmage.tres")
	var heroes: Array[UnitDef] = [
		load("res://data/units/knight.tres"), load("res://data/units/ranger.tres"),
		load("res://data/units/cleric.tres"),
	]
	for seed_value: int in 12:
		var rng := _rng(seed_value)
		var state := BattleSetup.encounter(board, boss, heroes, rng)
		Rules.begin(state)
		var turns: int = 0
		while state.winner() == Team.NONE and state.round_number < 40:
			var active := state.active()
			if active.team == Team.BOSS:
				Rules.apply(state, EndTurnCommand.create(active.id))
			else:
				HeroAI.play_turn(state, rng)
			turns += 1
			var seen: Dictionary = {}
			for unit: UnitState in state.units:
				if unit.is_alive():
					assert_false(seen.has(unit.pos), "seed %d: two units share %s" % [seed_value, unit.pos])
					seen[unit.pos] = true
					assert_false(state.board.blocks_move(unit.pos), "seed %d: a unit is inside a wall" % seed_value)
		assert_eq(state.winner(), Team.HERO, "seed %d: a passive boss loses (round %d)" % [seed_value, state.round_number])


# --- taunt -----------------------------------------------------------------------------


func test_a_knight_taunts_to_shield_a_ranger_the_boss_can_see() -> void:
	var state := TestBattles.from_text([
		"B.....",
		".K....",
		"......",
		"..R...",
	])
	var events := _play(state, 1)
	var taunts := _of_kind(events, BattleEvent.Kind.STATUS_APPLIED)
	var taunted: bool = false
	for event: BattleEvent in taunts:
		taunted = taunted or event.ref == Status.TAUNTED
	assert_true(taunted, "the Knight taunted the boss")


func test_a_knight_with_nobody_to_protect_does_not_waste_ap_on_taunt() -> void:
	var state := TestBattles.from_text([
		"B.K",
	])
	var events := _play(state, 1)
	var taunts: int = 0
	for event: BattleEvent in _of_kind(events, BattleEvent.Kind.STATUS_APPLIED):
		if event.ref == Status.TAUNTED:
			taunts += 1
	assert_eq(taunts, 0, "no ally to protect, so no Taunt")
