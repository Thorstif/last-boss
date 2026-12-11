extends GutTest
## The HUD widgets that hold a little logic of their own: AP pips, unit health bars, the Resolve
## counter text and the icon fallbacks.


func test_ap_pips_size_to_the_pool_and_clamp_the_preview() -> void:
	var pips: ApPips = autofree(ApPips.new())
	pips.set_ap(3, 8, 6, 5)
	assert_eq(pips.custom_minimum_size.x, ApPips.SPACING * 8, "one slot per AP the pool can hold")
	assert_eq(pips.get("_preview"), 3, "a preview never shows more AP than are held")


func test_unit_bars_follow_health_and_shield() -> void:
	var view: UnitView = autofree(UnitView.new())
	view.setup(1, Color.RED, 20)
	var fill: Sprite3D = view.get("_bar_fill")
	var shield: Sprite3D = view.get("_bar_shield")
	assert_eq(fill.region_rect.size.x, float(UnitView.BAR_SIZE.x), "full health, full bar")
	assert_false(shield.visible, "no shield, no shield strip")
	view.set_hp(5)
	view.set_shield(4)
	assert_eq(fill.region_rect.size.x, UnitView.BAR_SIZE.x * 0.25)
	assert_eq(fill.modulate, UnitView.BAR_LOW, "a quarter health reads red")
	assert_true(shield.visible)
	assert_true(view.label_text().begins_with("5/20"), "the label still leads with health")


func test_resolve_counter_text() -> void:
	var state := TestBattles.from_text(["B.K"])
	state.round_number = 4
	assert_eq(TurnStrip.resolve_text(state), "")
	state.round_number = 5
	assert_eq(TurnStrip.resolve_text(state), "Resolve in 2")
	state.round_number = 9
	assert_eq(TurnStrip.resolve_text(state), "Resolve +3")


func test_every_boss_spell_has_an_icon_and_the_hud_icons_load() -> void:
	var boss: UnitDef = load("res://data/units/archmage.tres")
	for ability: AbilityDef in boss.abilities:
		assert_not_null(ability.icon, "%s has an icon" % ability.id)
	var icons: UiIcons = load("res://data/ui/icons.tres")
	assert_not_null(icons.end_turn)
	assert_not_null(icons.cancel)
	assert_not_null(icons.speed)


func test_spent_pips_burst_and_refilled_pips_pop_back_in() -> void:
	var pips: ApPips = add_child_autofree(ApPips.new())
	pips.set_ap(6, 8, 6)
	assert_eq(pips.animating(), 0, "the first fill is shown as it is")
	pips.set_ap(3, 8, 6)
	assert_eq(pips.animating(), 3, "the three AP just spent burst")
	pips.set_ap(8, 8, 6)
	assert_eq(pips.animating(), 5, "the five regained pop in, one after another")
	await wait_seconds(0.8)
	assert_eq(pips.animating(), 0, "and then it settles")
