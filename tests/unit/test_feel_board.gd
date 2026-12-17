extends GutTest
## Game feel on the board: the aiming preview, multi-kill callouts, the room's tension as Resolve
## builds, and heroes' walk in. Units are numbered in reading order, boss first.


func _event(kind: BattleEvent.Kind, unit_id: int, source_id: int = -1, ref: StringName = &"") -> BattleEvent:
	var event := BattleEvent.make(kind, unit_id)
	event.source_id = source_id
	event.ref = ref
	return event


# --- aiming preview, multi-kills, tension, entrances --------------------------------------


func test_the_aiming_preview_matches_what_the_cast_really_does() -> void:
	var state := TestBattles.from_text(["B.H..", "....."])
	var command: Command = Commands.cast(0, &"arcane_bolt", Vector2i(2, 0))
	var hits: Dictionary = Feel.hit_preview(Rules.preview(state, command))
	var before: int = state.unit(1).hp
	Rules.apply(state, command)
	assert_eq(hits.keys(), [1], "only the hero is touched")
	assert_eq(hits[1]["damage"], before - state.unit(1).hp, "the preview's number is the real damage")
	assert_false(hits[1]["lethal"])


func test_the_aiming_preview_marks_a_kill() -> void:
	var state := TestBattles.from_text(["B.H..", "....."])
	state.unit(1).hp = 1
	var hits: Dictionary = Feel.hit_preview(Rules.preview(state, Commands.cast(0, &"arcane_bolt", Vector2i(2, 0))))
	assert_true(hits[1]["lethal"], "a skull for a hero it would kill")
	assert_eq(state.unit(1).hp, 1, "previewing changes nothing")


func test_one_spell_killing_two_heroes_is_a_double_kill() -> void:
	var state := TestBattles.from_text([".H.", "HBH", "..."])
	for id: int in [1, 2]:
		state.unit(id).hp = 1
	var events: Array[BattleEvent] = Rules.apply(state, Commands.cast(0, &"frost_nova", state.unit(0).pos))
	var kills: Dictionary = Feel.multi_kills(events, 0)
	assert_eq(kills.values(), [2], "two heroes fell to one Frost Nova (%s)" % [kills])
	var last_death: int = -1
	for index: int in events.size():
		if events[index].kind == BattleEvent.Kind.UNIT_DIED:
			last_death = index
	assert_eq(kills.keys(), [last_death], "called out after the second fall")
	assert_eq(Feel.callout_for(2), "Double kill!")
	assert_eq(Feel.callout_for(3), "Triple kill!")
	assert_eq(Feel.callout_for(4), "Party wiped!")
	assert_eq(Feel.callout_for(1), "", "one kill is just a kill")


func test_deaths_outside_the_boss_casts_are_not_multi_kills() -> void:
	var events: Array[BattleEvent] = [
		_event(BattleEvent.Kind.ABILITY_CAST, 0, -1, &"fireball"),
		_event(BattleEvent.Kind.UNIT_DIED, 1),
		_event(BattleEvent.Kind.TURN_STARTED, 2),
		_event(BattleEvent.Kind.UNIT_DIED, 2),  # a burn tick at turn start
		_event(BattleEvent.Kind.ABILITY_CAST, 3, -1, &"smite"),
		_event(BattleEvent.Kind.UNIT_DIED, 4),
		_event(BattleEvent.Kind.UNIT_DIED, 5),
	]
	assert_eq(Feel.multi_kills(events, 0), {})


func test_the_room_grows_tense_from_the_resolve_warning() -> void:
	var start: int = Combat.RESOLVE_ROUND - TurnStrip.RESOLVE_WARNING
	assert_eq(Feel.tension(1), 0.0, "calm at the start")
	assert_eq(Feel.tension(start), 0.0, "still calm when the warning first shows")
	assert_gt(Feel.tension(start + 1), 0.0, "then it warms")
	assert_gt(Feel.tension(Combat.RESOLVE_ROUND + 1), Feel.tension(Combat.RESOLVE_ROUND))
	assert_eq(Feel.tension(40), 1.0, "and tops out")


func test_heroes_walk_in_through_the_nearest_door() -> void:
	var board: BoardDef = load("res://data/boards/boss_room.tres")
	var tile := Vector2i(6, 6)
	var walk: Array[Vector2i] = Feel.entrance_walk(board, tile, 2)
	assert_false(board.in_bounds(walk[0]), "it starts outside the room")
	assert_true(board.doors.has(walk[2]), "comes through a door")
	assert_eq(walk[-1], tile, "and ends where the hero stands")
	for index: int in range(1, walk.size()):
		assert_eq(Grid.distance(walk[index - 1], walk[index]), 1, "one tile at a time (%s)" % [walk])
	for step: Vector2i in walk.slice(3):
		assert_false(board.blocks_move(step), "past the gateway, never through a wall or pillar")
