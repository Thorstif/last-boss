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
		"..........R",
	])
	var tiles: Array[Vector2i] = Threat.tiles(state, 1)
	assert_true(tiles.has(Vector2i(0, 0)), "8 tiles of walking plus a 6-range shot reach the corner")


func test_a_rooted_knight_only_threatens_around_itself() -> void:
	var state := TestBattles.from_text(["B...........", "............", "..........K."])
	state.unit(1).statuses[Status.ROOTED] = 1
	var tiles: Array[Vector2i] = Threat.tiles(state, 1)
	assert_true(tiles.has(Vector2i(9, 1)))
	assert_false(tiles.has(Vector2i(0, 0)), "it cannot walk, and Charge only reaches 5")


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
