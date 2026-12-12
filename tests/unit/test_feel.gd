extends GutTest
## Game feel: the decisions behind dodges, final blows, turn banners, hit sizes, settings and
## which look each ability gets. Units are numbered in reading order, boss first.

const ABILITIES: Array[String] = ["aimed_shot", "arcane_bolt", "blink", "charge", "fireball",
	"force_wave", "frost_nova", "mend", "prayer", "shot", "smite", "strike", "taunt"]


func _abilities() -> Dictionary:
	var found: Dictionary = {}
	for id: String in ABILITIES:
		var ability: AbilityDef = load("res://data/abilities/%s.tres" % id)
		found[ability.id] = ability
	return found


func _event(kind: BattleEvent.Kind, unit_id: int, source_id: int = -1, ref: StringName = &"") -> BattleEvent:
	var event := BattleEvent.make(kind, unit_id)
	event.source_id = source_id
	event.ref = ref
	return event


func _turn_of(state: BattleState, id: int) -> void:
	while state.active().id != id:
		Rules.apply(state, Commands.end_turn(state.active().id))


# --- dodges ------------------------------------------------------------------------------


func test_a_harmful_windup_that_hits_nobody_was_dodged() -> void:
	var events: Array[BattleEvent] = [
		_event(BattleEvent.Kind.WINDUP_RESOLVED, 1, -1, &"aimed_shot"),
		_event(BattleEvent.Kind.TURN_ENDED, 1),
	]
	assert_eq(Feel.dodged(events, _abilities()), [0])


func test_a_windup_that_deals_damage_was_not_dodged() -> void:
	var events: Array[BattleEvent] = [
		_event(BattleEvent.Kind.WINDUP_RESOLVED, 1, -1, &"aimed_shot"),
		_event(BattleEvent.Kind.DAMAGE, 0, 1),
		_event(BattleEvent.Kind.TURN_ENDED, 1),
	]
	assert_eq(Feel.dodged(events, _abilities()), [])


func test_a_windup_soaked_by_a_shield_was_not_dodged() -> void:
	var events: Array[BattleEvent] = [
		_event(BattleEvent.Kind.WINDUP_RESOLVED, 1, -1, &"charge"),
		_event(BattleEvent.Kind.SHIELD_CHANGED, 0),
	]
	assert_eq(Feel.dodged(events, _abilities()), [])


func test_a_healing_windup_is_never_dodged() -> void:
	var events: Array[BattleEvent] = [_event(BattleEvent.Kind.WINDUP_RESOLVED, 3, -1, &"prayer")]
	assert_eq(Feel.dodged(events, _abilities()), [])


func test_stepping_off_an_aimed_shot_in_a_real_battle_counts_as_a_dodge() -> void:
	var state := TestBattles.from_text(["B.....R", "......."])
	_turn_of(state, 1)
	Rules.apply(state, Commands.declare_windup(1, &"aimed_shot", Vector2i(0, 0)))
	assert_eq(state.active().id, 0, "the boss is up, with the lane marked")
	var events: Array[BattleEvent] = []
	events.append_array(Rules.apply(state, Commands.move(0, [Vector2i(0, 1)])))
	events.append_array(Rules.apply(state, Commands.end_turn(0)))
	var resolved: int = events.find_custom(func(e: BattleEvent) -> bool:
		return e.kind == BattleEvent.Kind.WINDUP_RESOLVED)
	assert_gt(resolved, -1, "the shot went off on the Ranger's turn")
	var abilities: Dictionary = {}
	for unit: UnitState in state.units:
		for ability: AbilityDef in unit.def.abilities:
			abilities[ability.id] = ability
	assert_eq(Feel.dodged(events, abilities), [resolved])
	assert_eq(state.unit(0).hp, state.unit(0).def.max_hp, "and the boss is unhurt")


# --- final blows and banners -----------------------------------------------------------


func test_the_death_that_ends_the_fight_is_the_final_blow() -> void:
	var events: Array[BattleEvent] = [
		_event(BattleEvent.Kind.DAMAGE, 1, 0),
		_event(BattleEvent.Kind.UNIT_DIED, 1, 0),
		_event(BattleEvent.Kind.BATTLE_ENDED, -1),
	]
	assert_true(Feel.is_final_blow(events, 1))
	assert_false(Feel.is_final_blow(events, 0), "a hit is not a death")


func test_a_death_with_turns_still_to_come_is_not() -> void:
	var events: Array[BattleEvent] = [
		_event(BattleEvent.Kind.UNIT_DIED, 1, 0),
		_event(BattleEvent.Kind.TURN_STARTED, 2),
		_event(BattleEvent.Kind.BATTLE_ENDED, -1),
	]
	assert_false(Feel.is_final_blow(events, 0))


func test_when_one_blow_kills_two_the_last_death_gets_the_moment() -> void:
	var events: Array[BattleEvent] = [
		_event(BattleEvent.Kind.UNIT_DIED, 1, 0),
		_event(BattleEvent.Kind.UNIT_DIED, 2, 0),
		_event(BattleEvent.Kind.BATTLE_ENDED, -1),
	]
	assert_false(Feel.is_final_blow(events, 0))
	assert_true(Feel.is_final_blow(events, 1))


func test_banners_mark_each_change_of_side_once() -> void:
	var shown: Array[String] = []
	var last: String = ""
	for unit_id: int in [1, 2, 0, 1, 2, 3, 0]:
		var text: String = Feel.banner_for(_event(BattleEvent.Kind.TURN_STARTED, unit_id), 0, last)
		if text != "":
			shown.append(text)
			last = text
	assert_eq(shown, ["Heroes' turn", "Your turn", "Heroes' turn", "Your turn"])


func test_only_turn_starts_get_banners() -> void:
	assert_eq(Feel.banner_for(_event(BattleEvent.Kind.TURN_ENDED, 0), 0, ""), "")


# --- sizes, settings and looks ---------------------------------------------------------


func test_bigger_hits_pop_bigger_up_to_a_cap() -> void:
	assert_lt(Feel.pop_size(2), Feel.pop_size(8))
	assert_eq(Feel.pop_size(100), Feel.POP_MAX)
	assert_eq(Feel.pop_size(1), Feel.POP_BASE)


func test_only_big_hits_freeze_the_action() -> void:
	assert_eq(Feel.hitstop_for(Feel.BIG_HIT - 1), 0.0)
	assert_gt(Feel.hitstop_for(Feel.BIG_HIT), 0.0)
	assert_lte(Feel.hitstop_for(50), 0.1, "never long enough to feel like lag")


func test_shake_grows_with_damage_and_stays_gentle() -> void:
	assert_lt(Feel.shake_for(2), Feel.shake_for(9))
	assert_lte(Feel.shake_for(99), 0.7)


func test_settings_default_on_and_remember_being_turned_off() -> void:
	var path := "user://test_feel_settings.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var book := HintBook.new(path)
	assert_true(Feel.from_settings(book).shake)
	assert_true(Feel.from_settings(book).vibration)
	book.set_setting(Feel.SHAKE_KEY, false)
	var feel: Feel = Feel.from_settings(HintBook.new(path))
	assert_false(feel.shake)
	assert_true(feel.vibration)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_every_ability_gets_the_look_its_kind_calls_for() -> void:
	var expected: Dictionary = {
		&"aimed_shot": SpellFx.Style.ARROW, &"arcane_bolt": SpellFx.Style.BOLT,
		&"blink": SpellFx.Style.BLINK, &"charge": SpellFx.Style.LUNGE,
		&"fireball": SpellFx.Style.FIREBALL, &"force_wave": SpellFx.Style.WAVE,
		&"frost_nova": SpellFx.Style.NOVA, &"mend": SpellFx.Style.MOTE,
		&"prayer": SpellFx.Style.PRAYER, &"shot": SpellFx.Style.ARROW,
		&"smite": SpellFx.Style.SMITE, &"strike": SpellFx.Style.LUNGE,
		&"taunt": SpellFx.Style.TAUNT,
	}
	var abilities: Dictionary = _abilities()
	for id: StringName in expected:
		assert_eq(SpellFx.style_for(abilities[id]), expected[id], String(id))


func test_an_untagged_ability_still_gets_a_bolt() -> void:
	assert_eq(SpellFx.style_for(AbilityDef.new()), SpellFx.Style.BOLT)


func test_the_title_offers_vibration_only_where_the_device_can_vibrate() -> void:
	assert_false(Feel.can_vibrate(), "a desktop has nothing to vibrate")
	for able: bool in [true, false]:
		Feel.can_vibrate_override = able
		var title: Title = (load("res://scenes/title/title.tscn") as PackedScene).instantiate()
		add_child_autofree(title)
		assert_eq(title.debug_state().get("vibration_toggle"), able)
		assert_true(title.debug_state().has("shake"))
	Feel.can_vibrate_override = null
