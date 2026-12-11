extends GutTest
## Hero AI wind-up rule: declare one that would hit the boss (or, for Prayer, restore enough
## health) with exactly its AP left, or with AP to spare when the hero would otherwise end its turn.


func _rng(seed_value: int = 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _turn_of(state: BattleState, id: int) -> void:
	while state.active().id != id:
		Rules.apply(state, EndTurnCommand.create(state.active().id))


func _of_kind(events: Array[BattleEvent], kind: BattleEvent.Kind) -> Array[BattleEvent]:
	var found: Array[BattleEvent] = []
	for event: BattleEvent in events:
		if event.kind == kind:
			found.append(event)
	return found


# --- wind-ups ----------------------------------------------------------------------------


func _declared(events: Array[BattleEvent]) -> Array[BattleEvent]:
	return _of_kind(events, BattleEvent.Kind.WINDUP_DECLARED)


func test_a_ranger_with_2_ap_left_and_the_boss_in_line_declares_aimed_shot() -> void:
	var state := TestBattles.from_text(["B.....R"])
	_turn_of(state, 1)
	state.unit(1).ap.current = 2
	var events := HeroAI.play_turn(state, _rng())
	assert_eq(_declared(events).size(), 1)
	assert_eq(_declared(events)[0].ref, &"aimed_shot")
	assert_eq(state.active().id, 0, "and the turn passed to the boss exactly once")


func test_a_ranger_with_ap_to_spare_and_nothing_better_to_do_declares() -> void:
	# Rooted and with Shot on cooldown, the Ranger's only other choice is ending its turn on 3 AP.
	var state := TestBattles.from_text(["B.....R"])
	_turn_of(state, 1)
	state.unit(1).ap.current = 3
	state.unit(1).cooldowns[&"shot"] = 1
	state.unit(1).statuses[Status.ROOTED] = 1
	var events := HeroAI.play_turn(state, _rng())
	assert_eq(_declared(events).size(), 1, "it winds up rather than wasting the AP")


func test_a_hero_with_a_better_use_for_its_ap_takes_it_before_winding_up() -> void:
	var state := TestBattles.from_text(["B.....R"])
	_turn_of(state, 1)
	state.unit(1).ap.current = 4
	state.unit(1).statuses[Status.ROOTED] = 1
	var events := HeroAI.play_turn(state, _rng())
	assert_eq(_of_kind(events, BattleEvent.Kind.ABILITY_CAST).size(), 1, "it shoots first")
	assert_eq(_declared(events).size(), 1, "then winds up with what is left")
	assert_lt(events.find(_of_kind(events, BattleEvent.Kind.ABILITY_CAST)[0]),
		events.find(_declared(events)[0]), "in that order")


func test_a_ranger_that_cannot_shoot_walks_into_line_and_declares() -> void:
	var state := TestBattles.from_text(["B......", ".......", "......R"])
	_turn_of(state, 1)
	state.unit(1).cooldowns[&"shot"] = 1
	var events := HeroAI.play_turn(state, _rng())
	assert_eq(_declared(events).size(), 1, "it winds up Aimed Shot instead of only walking")
	assert_true(state.unit(1).pos.x == 0 or state.unit(1).pos.y == 0, "from the boss's row or column")


func test_a_ranger_with_a_target_in_reach_shoots_rather_than_walking_into_line() -> void:
	var state := TestBattles.from_text(["B......", "......R"])
	_turn_of(state, 1)
	state.unit(1).ap.current = 3
	var events := HeroAI.play_turn(state, _rng())
	assert_eq(_of_kind(events, BattleEvent.Kind.ABILITY_CAST).size(), 1, "it shoots")
	assert_eq(_declared(events).size(), 0, "and keeps its 1 AP, too little to wind up")


func test_a_rooted_ranger_with_ap_to_spare_and_the_boss_out_of_line_just_ends_its_turn() -> void:
	var state := TestBattles.from_text(["B......", ".......", "......R"])
	_turn_of(state, 1)
	state.unit(1).ap.current = 3
	state.unit(1).cooldowns[&"shot"] = 1
	state.unit(1).statuses[Status.ROOTED] = 1
	assert_eq(_declared(HeroAI.play_turn(state, _rng())).size(), 0)


func test_a_ranger_does_not_declare_when_the_boss_is_not_in_line() -> void:
	var state := TestBattles.from_text(["B......", ".......", "......R"])
	_turn_of(state, 1)
	state.unit(1).ap.current = 2
	var played := HeroAI.play_turn(state, _rng())
	assert_eq(_declared(played).size(), 0)


func test_a_windup_on_cooldown_is_not_declared_again() -> void:
	var state := TestBattles.from_text(["B.....R"])
	_turn_of(state, 1)
	state.unit(1).cooldowns[&"aimed_shot"] = 1
	state.unit(1).ap.current = 2
	var events := HeroAI.play_turn(state, _rng())
	assert_eq(_declared(events).size(), 0)


func test_a_cleric_declares_prayer_when_enough_health_is_missing() -> void:
	var state := TestBattles.from_text(["B.......", "........", "K...C..."])
	state.unit(1).hp = 20
	_turn_of(state, 2)
	state.unit(2).hp = 6
	state.unit(2).ap.current = 2
	var events := HeroAI.play_turn(state, _rng())
	assert_eq(_declared(events).size(), 1)
	assert_eq(_declared(events)[0].ref, &"prayer")


func test_a_cleric_with_a_healthy_party_does_not_pray() -> void:
	var state := TestBattles.from_text(["B.......", "........", "K...C..."])
	_turn_of(state, 2)
	state.unit(2).ap.current = 2
	assert_eq(_declared(HeroAI.play_turn(state, _rng())).size(), 0)


func test_a_whole_run_of_ai_turns_never_breaks_a_rule() -> void:
	var state := TestBattles.from_text([
		"B........",
		".........",
		".........",
		".........",
		"..K.R.C..",
	])
	var rng := _rng(5)
	for _round: int in 8:
		if state.winner() != Team.NONE:
			break
		var active := state.active()
		if active.team == Team.HERO:
			HeroAI.play_turn(state, rng)
		else:
			Rules.apply(state, EndTurnCommand.create(active.id))
	assert_true(true, "reaching here means no illegal command was ever issued")
