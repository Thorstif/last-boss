extends GutTest
## The before-and-after numbers on the upgrade cards.

var _boss: UnitDef = load("res://data/units/archmage.tres")


func _up(id: String) -> UpgradeDef:
	return load("res://data/upgrades/%s.tres" % id)


func _lines(id: String, owned_ids: Array[String] = []) -> PackedStringArray:
	var owned: Array[UpgradeDef] = []
	for owned_id: String in owned_ids:
		owned.append(_up(owned_id))
	return UpgradePreview.lines(_boss, owned, _up(id))


func test_a_radius_upgrade_shows_the_old_and_new_radius() -> void:
	assert_eq(_lines("wide_blast"), PackedStringArray(["Fireball radius 1 → 2"]))


func test_overcharge_shows_both_its_numbers() -> void:
	var found: PackedStringArray = _lines("overcharge")
	assert_true(found.has("Arcane Bolt AP 2 → 3"), str(found))
	assert_true(found.has("Arcane Bolt damage 6 → 9"), str(found))


func test_the_numbers_start_from_what_is_already_owned() -> void:
	var found: PackedStringArray = _lines("vitality", ["deep_reserves"])
	assert_eq(found, PackedStringArray(["Health 50 → 65"]))


func test_a_pull_reads_as_a_pull() -> void:
	assert_eq(_lines("gravity_well"), PackedStringArray(["Force Wave: push 2 → pull 2"]))


func test_new_behaviour_has_no_numbers() -> void:
	assert_eq(_lines("pyromaniac").size(), 0, "a bonus vs Burning is behaviour, said by the description")
