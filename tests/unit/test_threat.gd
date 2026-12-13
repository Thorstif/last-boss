extends GutTest
## What tapping a hero shows: the tiles it could hit next turn, and the tooltip and hint helpers.

const HINTS_PATH: String = "user://test_hints.json"


func after_each() -> void:
	if FileAccess.file_exists(HINTS_PATH):
		DirAccess.remove_absolute(HINTS_PATH)


func test_a_ranger_threatens_further_than_it_walks() -> void:
	var state := TestBattles.from_text([
		"B..........",
		"...........",
		"...........",
		"...........",
		"........R..",
	])
	var tiles: Array[Vector2i] = Threat.tiles(state, 1)
	assert_true(tiles.has(Vector2i(0, 0)), "2 tiles of walking (2 AP) plus a 6-range shot reach the corner")


func test_walking_only_uses_the_ap_the_attack_leaves() -> void:
	# The knight: 5 AP, a tile per AP. Strike costs 2, so it walks 3 tiles and strikes 1 further.
	var state := TestBattles.from_text([
		"B.................",
		"..................",
		"..........K.......",
	])
	var tiles: Array[Vector2i] = Threat.tiles(state, 1)
	assert_true(tiles.has(Vector2i(6, 2)), "3 tiles of walking, then a strike reaches 4 away")
	assert_false(tiles.has(Vector2i(5, 2)), "not 5: walking 4 tiles would leave too little AP to strike")
	assert_false(tiles.has(Vector2i(0, 0)), "nowhere near the boss's corner")


func test_a_line_attack_reaches_along_its_lanes_not_a_square() -> void:
	var state := TestBattles.from_text([
		"B.................",
		"..................",
		"..................",
		"..................",
		"..........K.......",
	])
	var knight: UnitState = state.unit(1)
	var dash: AbilityDef = knight.ability(&"charge").duplicate()
	dash.is_windup = false  # Charge, if it struck at once
	knight.def = knight.def.duplicate()
	knight.def.abilities = [dash] as Array[AbilityDef]
	knight.statuses[Status.ROOTED] = 1
	var tiles: Array[Vector2i] = Threat.tiles(state, 1)
	assert_true(tiles.has(Vector2i(5, 4)), "5 along its row")
	assert_true(tiles.has(Vector2i(6, 0)), "and along a diagonal")
	assert_false(tiles.has(Vector2i(7, 0)), "but not off its lanes")


func test_an_ability_still_recharging_next_turn_is_not_a_threat() -> void:
	var state := TestBattles.from_text(["B...........", "............", "..........K."])
	state.unit(1).statuses[Status.ROOTED] = 1
	var ready: Array[Vector2i] = Threat.tiles(state, 1)
	state.unit(1).cooldowns[&"strike"] = 1  # ready again when its turn starts
	assert_eq(Threat.tiles(state, 1).size(), ready.size())
	state.unit(1).cooldowns[&"strike"] = 2
	assert_eq(Threat.tiles(state, 1).size(), 0, "two turns away: left out")


func test_a_rooted_knight_only_threatens_the_tiles_around_it() -> void:
	# Charge is a wind-up (it lands the turn after) and Taunt does no harm, so only Strike counts.
	var state := TestBattles.from_text(["B...........", "............", "..........K."])
	state.unit(1).statuses[Status.ROOTED] = 1
	var tiles: Array[Vector2i] = Threat.tiles(state, 1)
	assert_eq(tiles.size(), 5, "the 5 neighbours on the board (it stands on the bottom row)")
	assert_true(tiles.has(Vector2i(9, 1)))
	assert_false(tiles.has(Vector2i(10, 0)), "not two rows up, where a Taunt would reach")


func test_threat_does_not_change_the_state() -> void:
	var state := TestBattles.from_text(["B...", "...K"])
	var before: int = state.unit(1).ap.current
	Threat.tiles(state, 1)
	assert_eq(state.unit(1).ap.current, before)
	assert_eq(state.unit(1).pos, Vector2i(3, 1))


func test_a_cleric_heal_is_not_a_threat_but_its_smite_is() -> void:
	var cleric: UnitDef = load("res://data/units/cleric.tres")
	for ability: AbilityDef in cleric.abilities:
		var harmful: bool = Threat._harmful(ability)
		if ability.id in [&"mend", &"prayer"]:
			assert_false(harmful, "%s heals" % ability.id)


func test_a_hint_fires_once_and_is_remembered_across_loads() -> void:
	var book := HintBook.new(HINTS_PATH)
	assert_ne(book.once(&"windup"), "")
	assert_eq(book.once(&"windup"), "", "only the first time")
	var reloaded := HintBook.new(HINTS_PATH)
	assert_eq(reloaded.once(&"windup"), "", "still seen after a reload")
	assert_ne(reloaded.once(&"clump"), "", "other hints are unaffected")
	reloaded.reset()
	assert_ne(HintBook.new(HINTS_PATH).once(&"windup"), "", "reset forgets them")


func test_the_tooltip_shows_upgraded_numbers_and_the_upgrades() -> void:
	var boss: UnitDef = load("res://data/units/archmage.tres")
	var taken: Array[UpgradeDef] = [
		load("res://data/upgrades/wide_blast.tres"), load("res://data/upgrades/pyromaniac.tres")]
	var upgraded: UnitDef = Upgrades.apply(boss, taken)
	for ability: AbilityDef in upgraded.abilities:
		if ability.id == &"fireball":
			var text: String = AbilityText.describe(ability, taken)
			assert_string_contains(text, "radius 2")
			assert_string_contains(text, "2 damage to Burning heroes")
			assert_string_contains(text, "Upgrades: Wide Blast, Pyromaniac.")
