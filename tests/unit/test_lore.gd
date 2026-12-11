extends GutTest
## The game's voice: heroes get names and bios from the run seed, legends of a lost run come back
## by name, the log remembers the fallen, the tavern tells the run, and the Archmage's remarks
## stay rare.

var _board: BoardDef = load("res://data/boards/boss_room.tres")
var _boss: UnitDef = load("res://data/units/archmage.tres")
var _run_def: RunDef = load("res://data/runs/mvp_run.tres")


func _heroes(run: Run) -> Array[UnitState]:
	return run.new_battle(_board, _boss).living(Team.HERO)


func _win(run: Run) -> void:
	var state := run.new_battle(_board, _boss)
	for unit: UnitState in state.living(Team.HERO):
		unit.hp = 0
	run.record_result(state)


func test_every_hero_of_a_run_has_its_own_name_and_a_bio_and_the_seed_fixes_them() -> void:
	var run := Run.new(_run_def, _boss, 21)
	var again := Run.new(_run_def, _boss, 21)
	var seen: Dictionary[String, bool] = {}
	for fight: int in run.encounter_count():
		var mine: Array[UnitState] = _heroes(run)
		var theirs: Array[UnitState] = _heroes(again)
		for slot: int in mine.size():
			var hero: UnitState = mine[slot]
			assert_ne(hero.hero_name, "", "fight %d hero %d is named" % [fight + 1, slot])
			assert_ne(hero.bio, "", "and has a bio")
			assert_false(seen.has(hero.hero_name), "%s appears once a run" % hero.hero_name)
			seen[hero.hero_name] = true
			assert_eq(theirs[slot].hero_name, hero.hero_name, "the same seed names them the same")
		_win(run)
		_win(again)
	var other: Array[UnitState] = _heroes(Run.new(_run_def, _boss, 22))
	var first: Array[UnitState] = _heroes(Run.new(_run_def, _boss, 21))
	assert_ne(other[0].hero_name + other[1].hero_name, first[0].hero_name + first[1].hero_name,
		"another seed, other names")


func test_a_staged_party_bigger_than_the_drawn_one_reuses_no_name() -> void:
	var run := Run.new(_run_def, _boss, 1)
	var knight: UnitDef = load("res://data/units/knight.tres")
	var big: Array[UnitDef] = [knight, knight, knight, knight]
	var seen: Dictionary[String, bool] = {}
	for fight: int in 2:
		for hero: UnitState in run.new_battle(_board, _boss, big).living(Team.HERO):
			assert_false(seen.has(hero.hero_name), "%s appears once" % hero.hero_name)
			seen[hero.hero_name] = true
		_win(run)


func test_legends_that_are_not_a_list_are_ignored() -> void:
	assert_eq(Run.new(_run_def, _boss, 1, "junk").legends, [])
	assert_eq(Run.new(_run_def, _boss, 1, [{"name": "Hob"}, 3]).legends, [], "entries need a name and class")


func test_a_resumed_run_meets_the_same_people() -> void:
	var run := Run.new(_run_def, _boss, 5, [{"name": "Grimble", "class": "ranger", "fight": 3}])
	_win(run)
	_win(run)
	var resumed: Run = Run.from_dict(run.to_dict(), _run_def, _boss)
	var names: PackedStringArray = []
	var resumed_names: PackedStringArray = []
	for hero: UnitState in _heroes(run):
		names.append(hero.hero_name)
	for hero: UnitState in _heroes(resumed):
		resumed_names.append(hero.hero_name)
	assert_eq(resumed_names, names)
	assert_eq(resumed.legends, run.legends, "the legends are saved with the run")


func test_a_legend_comes_back_as_the_first_hero_of_its_class() -> void:
	var legend: Dictionary = {"name": "Grimble", "class": "ranger", "fight": 4}
	var run := Run.new(_run_def, _boss, 9, [legend])
	var found: UnitState = null
	for fight: int in run.encounter_count():
		for hero: UnitState in _heroes(run):
			if hero.hero_name == "Grimble":
				assert_null(found, "the legend comes back once")
				found = hero
			elif found == null and hero.def.id == &"ranger":
				fail_test("an earlier ranger was not the legend: %s" % hero.hero_name)
		_win(run)
	assert_not_null(found, "the legend is in the run")
	assert_eq(found.def.id, &"ranger")
	assert_eq(found.legend_fight, 4)
	assert_string_contains(found.bio, "fight 4")


func test_only_named_survivors_of_a_lost_fight_become_legends() -> void:
	var run := Run.new(_run_def, _boss, 3)
	var state := run.new_battle(_board, _boss)
	var heroes: Array[UnitState] = state.living(Team.HERO)
	heroes[0].hp = 0
	state.unit(0).hp = 0
	var legends: Array[Dictionary] = Run.survivors_of(state, 2)
	assert_eq(legends.size(), heroes.size() - 1)
	assert_eq(legends[0], {"name": heroes[1].hero_name, "class": String(heroes[1].def.id), "fight": 2})


func test_the_log_remembers_each_named_hero_who_fell() -> void:
	var run := Run.new(_run_def, _boss, 3)
	var state := run.new_battle(_board, _boss)
	var log := RunLog.new("dev", 3)
	log.begin_encounter(1, state)
	var hero: UnitState = state.living(Team.HERO)[0]
	hero.hp = 0
	log.observe(state, [BattleEvent.make(BattleEvent.Kind.UNIT_DIED, hero.id)])
	assert_eq(log.fallen, [{"name": hero.hero_name, "class": String(hero.def.id), "bio": hero.bio, "fight": 1,
		"tile": [hero.pos.x, hero.pos.y]}])
	assert_eq(RunLog.from_dict(log.to_dict()).fallen, log.fallen, "kept in the saved log")


func test_the_fallen_leave_trophies_where_they_fell_and_the_oldest_go_past_the_cap() -> void:
	var trophies := Trophies.new()
	add_child_autofree(trophies)
	var fallen: Array[Dictionary] = [
		{"name": "Odo", "class": "knight", "tile": [2, 2]}, {"name": "Hob", "class": "ranger", "tile": [5, 5]},
		{"name": "Nell", "class": "cleric", "tile": [5, 5]}, {"name": "Old", "class": "knight"}]
	trophies.show_fallen(fallen, func(tile: Vector2i) -> Vector3: return Vector3(tile.x, 0.0, tile.y))
	assert_eq(trophies.shown().size(), 3, "one each, except a record with no tile")
	assert_eq(trophies.get_child_count(), 3)
	var first: Vector3 = (trophies.get_child(0) as Node3D).position
	assert_almost_eq(first.x, 2.0, Trophies.SCATTER + 0.001, "near where Odo fell")
	trophies.show_fallen(fallen, func(tile: Vector2i) -> Vector3: return Vector3(tile.x, 0.0, tile.y))
	await wait_process_frames(1)
	assert_eq(trophies.get_child_count(), 3, "shown again, not added twice")
	assert_eq((trophies.get_child(0) as Node3D).position, first, "the same spot every time")
	var many: Array[Dictionary] = []
	for index: int in Trophies.MAX_ITEMS + 5:
		many.append({"name": "H%d" % index, "class": "knight", "tile": [1, 1]})
	trophies.show_fallen(many, func(tile: Vector2i) -> Vector3: return Vector3(tile.x, 0.0, tile.y))
	assert_eq(trophies.shown().size(), Trophies.MAX_ITEMS)
	assert_eq(trophies.shown()[0]["name"], "H5", "the oldest are cleared away first")


func test_names_show_on_the_notice_and_the_hero_card() -> void:
	var run := Run.new(_run_def, _boss, 3, [])
	var heroes: Array[UnitState] = _heroes(run)
	var notice: PackedStringArray = BattleText.notice(1, 6, heroes)
	var title: String = "%s the %s" % [heroes[0].hero_name, heroes[0].def.display_name]
	assert_eq(BattleText.hero_title(heroes[0]), title)
	assert_string_contains(notice[1], title)
	var card: String = BattleText.info_card(heroes[0])
	assert_string_contains(card, title)
	assert_string_contains(card, "%s %s." % [heroes[0].hero_name, heroes[0].bio])
	var unnamed := UnitState.new(1, heroes[0].def, Team.HERO)
	assert_eq(BattleText.hero_title(unnamed), heroes[0].def.display_name, "no name: just the class")


func test_the_tavern_tells_a_won_and_a_lost_run() -> void:
	var lore: LoreDef = _run_def.lore
	var fallen: Array[Dictionary] = [
		{"name": "Odo", "class": "knight", "bio": "brought a packed lunch", "fight": 1}]
	var won: PackedStringArray = BattleText.tavern_account(lore, true, 6, fallen, [], 1)
	assert_eq(won[0], lore.tavern_won % 1)
	assert_eq(won[1], "Among the fallen: Odo the Knight, who brought a packed lunch.")
	var killers: Array[Dictionary] = [
		{"name": "Mira", "class": "cleric", "fight": 3}, {"name": "Hob", "class": "ranger", "fight": 3}]
	var lost: PackedStringArray = BattleText.tavern_account(lore, false, 3, fallen, killers, 1)
	assert_string_contains(lost[0], "Mira the Cleric and Hob the Ranger")
	assert_eq(lost[-1], lore.tavern_toll % 1)
	assert_eq(BattleText.tavern_account(null, true, 6, fallen, [], 1).size(), 0, "no lore, no account")


func test_each_remark_is_made_at_most_once_a_fight_and_lines_take_turns() -> void:
	var barks := Barks.new(_run_def.lore)
	var first: String = barks.line(Barks.DODGE)
	assert_eq(first, _run_def.lore.bark_dodge[0])
	assert_eq(barks.line(Barks.DODGE), "", "once a fight")
	assert_ne(barks.line(Barks.HURT), "", "other kinds still may")
	barks.new_fight()
	assert_eq(barks.line(Barks.DODGE), _run_def.lore.bark_dodge[1], "next fight, the next line")
	assert_eq(Barks.new().line(Barks.DODGE), "", "without lore the Archmage is silent")
	assert_eq(barks.last_words("Odo"), barks.last_words("Odo"), "a name always says the same")
	assert_eq(barks.last_words(""), "")


func test_last_words_go_to_heroes_who_fall_alone_and_not_to_the_last_blow() -> void:
	var died := func(unit: int) -> BattleEvent: return BattleEvent.make(BattleEvent.Kind.UNIT_DIED, unit)
	var cast := BattleEvent.make(BattleEvent.Kind.ABILITY_CAST, 0)
	var ended := BattleEvent.make(BattleEvent.Kind.BATTLE_ENDED, -1)
	var events: Array[BattleEvent] = [cast, died.call(1), cast, died.call(2), died.call(3), cast, died.call(4), ended]
	assert_eq(Feel.lone_deaths(events, 0), [1], "a lone fall speaks; a double kill and the final blow do not")
