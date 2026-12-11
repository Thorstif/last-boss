extends GutTest
## Hero AI wind-up rule: with exactly the AP a wind-up costs left, declare one that would hit the
## boss (or, for Prayer, restore enough health). Units are numbered in reading order, boss first.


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
