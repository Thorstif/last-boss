extends GutTest
## Saving a run and its playtest log, and reading them back.

var _run_def: RunDef = load("res://data/runs/mvp_run.tres")
var _boss: UnitDef = load("res://data/units/archmage.tres")


func _upgrade(id: String) -> UpgradeDef:
	return load("res://data/upgrades/%s.tres" % id)


func test_a_run_survives_a_round_trip_through_json() -> void:
	var run := Run.new(_run_def, _boss, 77)
	run.index = 3
	run.boss_hp = 41
	run.take(_upgrade("ignite"))
	run.take(_upgrade("vitality"))
	var data: Variant = JSON.parse_string(JSON.stringify(run.to_dict()))
	var back: Run = Run.from_dict(data, _run_def, _boss)
	assert_eq(back.run_seed, 77)
	assert_eq(back.index, 3)
	assert_eq(back.boss_hp, run.boss_hp)
	assert_eq(back.upgrades, run.upgrades)
	assert_eq(_names(back.party()), _names(run.party()), "the seed draws the same parties")
	assert_eq(back.offer(), run.offer(), "and the same offers")


func test_unknown_upgrades_are_dropped_and_bad_saves_refused() -> void:
	var back: Run = Run.from_dict(
		{"seed": 5, "index": 1, "boss_hp": 30, "upgrades": ["ignite", "no_such_upgrade"]}, _run_def, _boss)
	assert_eq(back.upgrades.size(), 1)
	assert_null(Run.from_dict({"index": 1}, _run_def, _boss), "no seed")
	assert_null(Run.from_dict({"seed": 5, "index": 99}, _run_def, _boss), "past the last fight")


func test_the_log_counts_casts_windups_and_who_hurt_the_boss() -> void:
	var state := TestBattles.from_text(["B.R"])
	var log := RunLog.new("test", 9)
	log.begin_encounter(1, state)
	var events: Array[BattleEvent] = []
	var cast := BattleEvent.make(BattleEvent.Kind.ABILITY_CAST, 0)
	cast.ref = &"fireball"
	events.append(cast)
	events.append(BattleEvent.make(BattleEvent.Kind.WINDUP_DECLARED, 1))
	events.append(BattleEvent.make(BattleEvent.Kind.WINDUP_RESOLVED, 1))
	var hit := BattleEvent.make(BattleEvent.Kind.DAMAGE, 0)
	hit.source_id = 1
	hit.amount = 8
	events.append(hit)
	log.observe(state, events)
	log.note_end_turn(3)
	var record: Dictionary = log.encounters[0]
	assert_eq(record["casts"], {"fireball": 1})
	assert_eq(record["windups"], {"declared": 1, "landed": 1, "cancelled": 0})
	assert_eq(record["damage_to_boss"], {"ranger": 8})
	assert_eq(record["ap_unspent"], 3)
	assert_eq(log.deadliest_class(), "ranger")


func test_restarting_a_fight_replaces_its_unfinished_record() -> void:
	var state := TestBattles.from_text(["B.R"])
	var log := RunLog.new()
	log.begin_encounter(1, state)
	log.begin_encounter(1, state)
	assert_eq(log.encounters.size(), 1)
	var back: RunLog = RunLog.from_dict(JSON.parse_string(JSON.stringify(log.to_dict())))
	assert_eq(back.encounters.size(), 1)


func _names(heroes: Array[UnitDef]) -> String:
	var ids: PackedStringArray = []
	for hero: UnitDef in heroes:
		ids.append(String(hero.id))
	return "+".join(ids)
