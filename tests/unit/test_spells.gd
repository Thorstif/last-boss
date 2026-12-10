extends GutTest
## Fireball, Frost Nova and Blink, plus the targeting helpers. Shipped data, from the design table:
##   Arcane Bolt  2 AP, cooldown 0, range 6, one unit in sight, 6 damage
##   Fireball     3 AP, cooldown 2, range 5, tile radius 1, 5 damage and Burning for 2
##   Frost Nova   2 AP, cooldown 3, self radius 1, 3 damage and Chilled for 1
##   Blink        1 AP, cooldown 2, range 4, empty tile in sight, teleport
## The boss is on the left of each picture and always unit 0; heroes are 1, 2, ... in reading order.


func _cast(state: BattleState, ability: StringName, target: Vector2i) -> Array[BattleEvent]:
	return Rules.apply(state, CastCommand.create(0, ability, target))


func _why(state: BattleState, ability: StringName, target: Vector2i) -> String:
	return Rules.illegal_reason(state, CastCommand.create(0, ability, target))


# --- Fireball ------------------------------------------------------------------------


func test_fireball_hits_every_enemy_in_radius_1_and_burns_them() -> void:
	var state := TestBattles.from_text(["B...HH.H"])
	_cast(state, &"fireball", Vector2i(4, 0))
	assert_eq(state.unit(1).hp, 15, "on the target")
	assert_eq(state.unit(2).hp, 15, "next to it")
	assert_eq(state.unit(3).hp, 20, "two tiles away is clear")
	assert_eq(state.unit(1).statuses[Status.BURNING], 2)
	assert_false(state.unit(3).statuses.has(Status.BURNING))
	assert_eq(state.unit(0).ap.current, 3)


func test_fireball_can_target_an_empty_tile_and_spares_the_casters_side() -> void:
	var state := TestBattles.from_text(["B.M.H"])
	_cast(state, &"fireball", Vector2i(3, 0))
	assert_eq(state.unit(1).hp, 60, "an ally in the blast is untouched")
	assert_eq(state.unit(2).hp, 15, "the hero next to the target is hit")


func test_fireball_range_is_5_and_needs_sight() -> void:
	var state := TestBattles.from_text(["B......", "#......"])
	assert_eq(_why(state, &"fireball", Vector2i(5, 0)), "")
	assert_ne(_why(state, &"fireball", Vector2i(6, 0)), "")
	var walled := TestBattles.from_text(["B.#...."])
	assert_ne(_why(walled, &"fireball", Vector2i(4, 0)), "")


func test_fireball_cannot_target_a_wall() -> void:
	var state := TestBattles.from_text(["B.#.H"])
	assert_ne(_why(state, &"fireball", Vector2i(2, 0)), "")


# --- Frost Nova ----------------------------------------------------------------------


func test_nova_hits_the_adjacent_ring_only() -> void:
	var state := TestBattles.from_text(["BH.H"])
	_cast(state, &"frost_nova", Vector2i(0, 0))
	assert_eq(state.unit(1).hp, 17)
	assert_eq(state.unit(1).statuses[Status.CHILLED], 1)
	assert_eq(state.unit(2).hp, 20, "two tiles away is clear")
	assert_eq(state.unit(0).ap.current, 4)


func test_nova_ignores_sight_and_walls_do_not_shield_the_adjacent_diagonal() -> void:
	var state := TestBattles.from_text(["B#", "#H"])
	_cast(state, &"frost_nova", Vector2i(0, 0))
	assert_eq(state.unit(1).hp, 17)


func test_nova_must_be_aimed_at_the_caster() -> void:
	var state := TestBattles.from_text(["BH"])
	assert_ne(_why(state, &"frost_nova", Vector2i(1, 0)), "")


# --- Blink ---------------------------------------------------------------------------


func test_blink_teleports_for_1_ap_and_reports_both_tiles() -> void:
	var state := TestBattles.from_text(["B...H"])
	var events := _cast(state, &"blink", Vector2i(3, 0))
	assert_eq(state.unit(0).pos, Vector2i(3, 0))
	assert_eq(state.unit(0).ap.current, 5)
	var moved := events.filter(func(e: BattleEvent) -> bool: return e.kind == BattleEvent.Kind.UNIT_TELEPORTED)
	assert_eq(moved.size(), 1)
	assert_eq(moved[0].tiles, [Vector2i(0, 0), Vector2i(3, 0)] as Array[Vector2i])


func test_blink_needs_an_empty_floor_tile_in_range_and_sight() -> void:
	var state := TestBattles.from_text(["B.#..H.."])
	assert_ne(_why(state, &"blink", Vector2i(2, 0)), "", "a wall")
	assert_ne(_why(state, &"blink", Vector2i(3, 0)), "", "behind a wall, out of sight")
	assert_ne(_why(state, &"blink", Vector2i(5, 0)), "", "occupied")
	var open := TestBattles.from_text(["B....H."])
	assert_eq(_why(open, &"blink", Vector2i(4, 0)), "", "4 away")
	assert_ne(_why(open, &"blink", Vector2i(5, 0)), "", "5 away and occupied")


func test_blink_can_leap_over_units() -> void:
	var state := TestBattles.from_text(["BH.."])
	assert_eq(_why(state, &"blink", Vector2i(2, 0)), "", "units do not block sight")


# --- targeting helpers ---------------------------------------------------------------


func test_valid_targets_match_is_valid() -> void:
	var state := TestBattles.from_text([
		"B.....",
		"......",
		"P...H.",
	])
	var boss: UnitState = state.unit(0)
	for ability: AbilityDef in boss.def.abilities:
		var valid: Array[Vector2i] = Targeting.valid_targets(state, boss, ability)
		for y: int in 3:
			for x: int in 6:
				var cell := Vector2i(x, y)
				assert_eq(valid.has(cell), Targeting.is_valid(state, boss, ability, cell), "%s %s" % [ability.id, cell])
	var bolt: AbilityDef = boss.ability(&"arcane_bolt")
	assert_eq(Targeting.valid_targets(state, boss, bolt), [Vector2i(4, 2)] as Array[Vector2i])


func test_area_follows_the_target_or_the_caster() -> void:
	var state := TestBattles.from_text(["B....."])
	var boss: UnitState = state.unit(0)
	var fireball: AbilityDef = boss.ability(&"fireball")
	var nova: AbilityDef = boss.ability(&"frost_nova")
	var bolt: AbilityDef = boss.ability(&"arcane_bolt")
	assert_eq(Targeting.area(state, boss, fireball, Vector2i(3, 0)).size(), 3, "a square clipped to one row")
	assert_eq(Targeting.area(state, boss, nova, Vector2i(0, 0)).size(), 2, "clipped by the board edge")
	assert_eq(Targeting.area(state, boss, bolt, Vector2i(3, 0)), [Vector2i(3, 0)] as Array[Vector2i])
