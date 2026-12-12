extends GutTest
## Wind-ups (design: a strong hero ability is declared, marks tiles, ends the turn and resolves at
## the start of that hero's next turn; stun or push cancels it) plus Rooted and Stunned.
## Units are numbered in reading order, boss (B) first.


func _turn_of(state: BattleState, id: int) -> void:
	while state.active().id != id:
		Rules.apply(state, EndTurnCommand.create(state.active().id))


func _declare(state: BattleState, who: int, ability: StringName, target: Vector2i) -> Array[BattleEvent]:
	return Rules.apply(state, DeclareWindupCommand.create(who, ability, target))


func _why_declare(state: BattleState, who: int, ability: StringName, target: Vector2i) -> String:
	return Rules.illegal_reason(state, DeclareWindupCommand.create(who, ability, target))


func _kinds(events: Array[BattleEvent], kind: BattleEvent.Kind) -> Array[BattleEvent]:
	var found: Array[BattleEvent] = []
	for event: BattleEvent in events:
		if event.kind == kind:
			found.append(event)
	return found


# --- declaring -----------------------------------------------------------------------


func test_declaring_costs_ap_marks_tiles_and_ends_the_turn() -> void:
	var state := TestBattles.from_text(["B.....R"])
	_turn_of(state, 1)
	var events := _declare(state, 1, &"aimed_shot", Vector2i(0, 0))
	var ranger := state.unit(1)
	assert_true(ranger.has_windup())
	assert_eq(ranger.windup_tiles.size(), 6, "the lane runs to the wall")
	assert_eq(_kinds(events, BattleEvent.Kind.WINDUP_DECLARED).size(), 1)
	assert_eq(state.active().id, 0, "the turn passed to the boss")
	assert_eq(ranger.cooldowns.get(&"aimed_shot"), 2)


func test_a_windup_cannot_be_cast_directly_and_only_a_windup_can_be_declared() -> void:
	var state := TestBattles.from_text(["B...R"])
	_turn_of(state, 1)
	assert_ne(Rules.illegal_reason(state, CastCommand.create(1, &"aimed_shot", Vector2i(0, 0))), "")
	assert_ne(_why_declare(state, 1, &"shot", Vector2i(0, 0)), "", "Shot is not a wind-up")


func test_a_unit_holds_only_one_windup_and_respects_cooldown() -> void:
	var state := TestBattles.from_text(["B....R"])
	_turn_of(state, 1)
	_declare(state, 1, &"aimed_shot", Vector2i(0, 0))
	_turn_of(state, 1)
	assert_false(state.unit(1).has_windup(), "it resolved at the start of that turn")
	assert_ne(_why_declare(state, 1, &"aimed_shot", Vector2i(0, 0)), "", "cooldown 2, 1 turn passed")


# --- resolving -----------------------------------------------------------------------


func test_aimed_shot_hits_the_whole_lane_for_8_when_the_turn_comes_round() -> void:
	var state := TestBattles.from_text(["B.K...R"])
	_turn_of(state, 2)
	_declare(state, 2, &"aimed_shot", Vector2i(0, 0))
	assert_eq(state.unit(0).hp, 60, "nothing lands until the next turn")
	_turn_of(state, 2)
	assert_eq(state.unit(0).hp, 52, "the boss took 8")
	assert_eq(state.unit(1).hp, state.unit(1).def.max_hp, "the Knight in the lane is not hit")


func test_stepping_off_the_marked_tiles_dodges_it() -> void:
	var state := TestBattles.from_text(["B....R", "......"])
	_turn_of(state, 1)
	_declare(state, 1, &"aimed_shot", Vector2i(0, 0))
	state.unit(0).pos = Vector2i(0, 1)
	_turn_of(state, 1)
	assert_eq(state.unit(0).hp, 60)


func test_charge_does_6_and_roots_the_boss() -> void:
	var state := TestBattles.from_text(["B..K"])
	_turn_of(state, 1)
	_declare(state, 1, &"charge", Vector2i(0, 0))
	_turn_of(state, 1)
	assert_eq(state.unit(0).hp, 54)
	assert_true(state.unit(0).statuses.has(Status.ROOTED))


func test_prayer_heals_every_hero_for_5_wherever_they_stand() -> void:
	var state := TestBattles.from_text(["B.......", "........", "K......C"])
	state.unit(1).hp = 20
	state.unit(2).hp = 10
	_turn_of(state, 2)
	_declare(state, 2, &"prayer", Vector2i(7, 2))
	_turn_of(state, 2)
	assert_eq(state.unit(1).hp, 25)
	assert_eq(state.unit(2).hp, 14, "healed 4: capped at its 14 maximum")


func test_a_dead_hero_never_resolves_its_windup() -> void:
	var state := TestBattles.from_text(["B..KR"])
	_turn_of(state, 1)
	_declare(state, 1, &"charge", Vector2i(0, 0))
	state.unit(1).hp = 0
	_turn_of(state, 0)
	Rules.apply(state, EndTurnCommand.create(0))
	assert_eq(state.unit(0).hp, 60)


# --- cancelling ----------------------------------------------------------------------


func test_force_wave_pushes_the_hero_back_and_cancels_its_windup() -> void:
	var state := TestBattles.from_text(["B..R...."])
	_turn_of(state, 1)
	_declare(state, 1, &"aimed_shot", Vector2i(0, 0))
	_turn_of(state, 0)
	var events := Rules.apply(state, CastCommand.create(0, &"force_wave", Vector2i(3, 0)))
	assert_eq(state.unit(1).pos, Vector2i(5, 0), "pushed 2 tiles away")
	assert_false(state.unit(1).has_windup())
	assert_eq(_kinds(events, BattleEvent.Kind.WINDUP_CANCELLED).size(), 1)
	_turn_of(state, 1)
	assert_eq(state.unit(0).hp, 60, "so nothing resolved")


func test_a_push_into_a_wall_does_3_damage() -> void:
	var state := TestBattles.from_text(["B.R#"])
	_turn_of(state, 0)
	Rules.apply(state, CastCommand.create(0, &"force_wave", Vector2i(2, 0)))
	assert_eq(state.unit(1).pos, Vector2i(2, 0), "no room to move")
	assert_eq(state.unit(1).hp, state.unit(1).def.max_hp - 3)


func test_a_slam_is_marked_with_where_it_stopped_and_what_it_hit() -> void:
	var state := TestBattles.from_text(["B.R.P"])
	_turn_of(state, 0)
	var events := Rules.apply(state, CastCommand.create(0, &"force_wave", Vector2i(2, 0)))
	var hits: Array[BattleEvent] = _kinds(events, BattleEvent.Kind.DAMAGE)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].ref, Effects.SLAM)
	assert_eq(hits[0].tiles, [Vector2i(3, 0), Vector2i(4, 0)] as Array[Vector2i], "stopped at 3, the pillar at 4")
	var clear := TestBattles.from_text(["B.R..."])
	_turn_of(clear, 0)
	var free := Rules.apply(clear, CastCommand.create(0, &"force_wave", Vector2i(2, 0)))
	assert_eq(_kinds(free, BattleEvent.Kind.DAMAGE).size(), 0, "a push with room to spare does no damage")


func test_the_cast_preview_names_what_the_hero_slams_into() -> void:
	var wall := TestBattles.from_text(["B.R#"])
	_turn_of(wall, 0)
	var force_wave: AbilityDef = wall.unit(0).ability(&"force_wave")
	assert_string_contains(BattleText.cast_summary(wall, 0, force_wave, Vector2i(2, 0)),
		"Ranger -3 (slammed into the wall)")
	var pillar := TestBattles.from_text(["B.RP"])
	_turn_of(pillar, 0)
	assert_string_contains(BattleText.cast_summary(pillar, 0, force_wave, Vector2i(2, 0)), "into a pillar")
	var crowd := TestBattles.from_text(["B.RK#"])
	_turn_of(crowd, 0)
	assert_string_contains(BattleText.cast_summary(crowd, 0, force_wave, Vector2i(2, 0)),
		"Ranger -3 (slammed into the Knight)")


func test_a_push_stopped_halfway_still_hurts() -> void:
	var state := TestBattles.from_text(["B.R#."])
	_turn_of(state, 0)
	Rules.apply(state, CastCommand.create(0, &"force_wave", Vector2i(2, 0)))
	assert_eq(state.unit(1).pos, Vector2i(2, 0))
	var open := TestBattles.from_text(["B.R.#"])
	_turn_of(open, 0)
	Rules.apply(open, CastCommand.create(0, &"force_wave", Vector2i(2, 0)))
	assert_eq(open.unit(1).pos, Vector2i(3, 0), "one tile, then the wall")
	assert_eq(open.unit(1).hp, open.unit(1).def.max_hp - 3)


func test_pushing_a_unit_into_another_blocks_it_and_the_far_one_moves_first() -> void:
	var state := TestBattles.from_text(["B.RK..."])
	_turn_of(state, 0)
	Rules.apply(state, CastCommand.create(0, &"force_wave", Vector2i(3, 0)))
	assert_eq(state.unit(2).pos, Vector2i(5, 0), "the far unit went first")
	assert_eq(state.unit(1).pos, Vector2i(4, 0), "and the near one followed into the gap")


func test_force_wave_lane_is_4_long_and_hits_only_enemies() -> void:
	var state := TestBattles.from_text(["BM.R...K"])
	_turn_of(state, 0)
	Rules.apply(state, CastCommand.create(0, &"force_wave", Vector2i(3, 0)))
	assert_eq(state.unit(1).pos, Vector2i(1, 0), "an ally stands untouched")
	assert_eq(state.unit(2).pos, Vector2i(5, 0))
	assert_eq(state.unit(3).pos, Vector2i(7, 0), "out of the 4-tile lane")


func test_force_wave_needs_a_straight_line() -> void:
	var state := TestBattles.from_text(["B..", "...", "..R"])
	_turn_of(state, 0)
	assert_eq(Rules.illegal_reason(state, CastCommand.create(0, &"force_wave", Vector2i(2, 2))), "")
	_turn_of(state, 0)
	var crooked := Vector2i(2, 1)
	assert_ne(Rules.illegal_reason(state, CastCommand.create(0, &"force_wave", crooked)), "", "off every line")


func test_a_pillar_stops_a_lane() -> void:
	var state := TestBattles.from_text(["B.P.R"])
	_turn_of(state, 0)
	assert_ne(Rules.illegal_reason(state, CastCommand.create(0, &"force_wave", Vector2i(4, 0))), "")


func test_a_stun_cancels_a_windup_and_costs_the_turn() -> void:
	var state := TestBattles.from_text(["B..K"])
	_turn_of(state, 1)
	_declare(state, 1, &"charge", Vector2i(0, 0))
	var events: Array[BattleEvent] = []
	Combat.apply_status(state.unit(1), Status.STUNNED, 1, 0, events)
	assert_false(state.unit(1).has_windup())
	assert_eq(_kinds(events, BattleEvent.Kind.WINDUP_CANCELLED).size(), 1)
	_turn_of(state, 0)
	Rules.apply(state, EndTurnCommand.create(0))
	assert_ne(state.active().id, 1, "the stunned Knight's turn was skipped")
	assert_false(state.unit(1).statuses.has(Status.STUNNED), "and the stun is spent")


# --- rooted ------------------------------------------------------------------------------


func test_a_rooted_unit_cannot_walk_or_blink() -> void:
	var state := TestBattles.from_text(["B.."])
	state.unit(0).statuses[Status.ROOTED] = 1
	_turn_of(state, 0)
	var path: Array[Vector2i] = [Vector2i(1, 0)]
	assert_ne(Rules.illegal_reason(state, MoveCommand.create(0, path)), "")
	assert_ne(Rules.illegal_reason(state, CastCommand.create(0, &"blink", Vector2i(2, 0))), "")
	assert_eq(Rules.reachable_tiles(state, 0).size(), 0)


func test_a_rooted_unit_can_still_cast() -> void:
	var state := TestBattles.from_text(["B.R"])
	state.unit(0).statuses[Status.ROOTED] = 1
	_turn_of(state, 0)
	assert_eq(Rules.illegal_reason(state, CastCommand.create(0, &"arcane_bolt", Vector2i(2, 0))), "")
