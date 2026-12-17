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
	var fill: Sprite3D = view.bar.get("_fill")
	var shield: Sprite3D = view.bar.get("_shield_strip")
	assert_eq(fill.region_rect.size.x, float(HealthBar.SIZE.x), "full health, full bar")
	assert_false(shield.visible, "no shield, no shield strip")
	view.set_hp(5)
	view.set_shield(4)
	assert_eq(fill.region_rect.size.x, HealthBar.SIZE.x * 0.25)
	assert_eq(fill.modulate, HealthBar.LOW, "a quarter health reads red")
	assert_true(shield.visible)
	assert_true(view.label_text().begins_with("5/20"), "the label still leads with health")
	assert_true(view.bar.low(), "a quarter health is low: the body flickers")


func test_bars_have_round_ends_at_any_width() -> void:
	var view: UnitView = autofree(UnitView.new())
	view.setup(1, Color.RED, 20)
	view.set_hp(10)
	var fill: Sprite3D = view.bar.get("_fill")
	var image: Image = fill.texture.get_image()
	assert_eq(image.get_width(), HealthBar.SIZE.x / 2, "half health: a half-length pill")
	assert_eq(image.get_pixel(0, 0).a, 0.0, "the corners are cut away")
	assert_eq(image.get_pixel(image.get_width() - 1, 0).a, 0.0, "at both ends")
	assert_eq(image.get_pixel(image.get_width() / 2, HealthBar.SIZE.y / 2).a, 1.0, "the middle is solid")


func test_a_dark_plate_wraps_the_health_text_and_bar() -> void:
	var view: UnitView = autofree(UnitView.new())
	view.setup(1, Color.RED, 20)
	var plate: Sprite3D = view.get("_plate")
	var one_line: Vector2 = plate.texture.get_size()
	assert_lt(plate.position.y, view.bar.position.y, "it starts below the bar")
	assert_gt(one_line.x * plate.pixel_size, HealthBar.SIZE.x * HealthBar.PIXEL, "and is wider than it")
	view.set_shield(5)
	assert_gt(plate.texture.get_size().y, one_line.y, "a second line (Shield 5) makes it taller")


func test_a_hit_leaves_a_trail_that_drains_after_a_moment() -> void:
	var view: UnitView = add_child_autofree(UnitView.new())
	view.setup(1, Color.RED, 20)
	view.set_hp(10)
	assert_almost_eq(view.bar.trail_gap(), 0.5, 0.01, "the trail still shows the health just lost")
	await wait_seconds(HealthBar.TRAIL_DELAY + HealthBar.TRAIL_SECONDS + 0.1)
	assert_almost_eq(view.bar.trail_gap(), 0.0, 0.01, "then drains down to the new health")
	view.set_hp(15)
	assert_almost_eq(view.bar.trail_gap(), 0.0, 0.01, "healing fills at once, no trail")


func test_the_aiming_preview_shows_the_chunk_the_number_and_a_skull_for_kills() -> void:
	var view: UnitView = autofree(UnitView.new())
	view.setup(1, Color.RED, 20)
	view.bar.preview(7, 0, false)
	assert_eq(view.bar.preview_text(), "-7")
	view.bar.preview(20, 3, true)
	assert_eq(view.bar.preview_text(), "-20 (-3) KO", "shield loss in brackets")
	view.bar.clear_preview()
	assert_eq(view.bar.preview_text(), "")


func test_statuses_and_shields_show_on_the_board() -> void:
	var view: UnitView = autofree(UnitView.new())
	view.setup(1, Color.RED, 20)
	view.add_status(&"burning")
	view.add_status(&"stunned")
	view.add_status(&"taunted")
	view.set_shield(5)
	assert_eq(view.shown_effects(), ["burning", "stunned", "shield"] as Array[String],
		"embers, stars and a bubble (Taunt is a tether, drawn by the presenter)")
	view.set_shield(0)
	view.remove_status(&"burning")
	assert_eq(view.shown_effects(), ["stunned"] as Array[String], "a broken shield and a spent burn go")


func test_resolve_counter_text() -> void:
	var state := TestBattles.from_text(["B.K"])
	state.round_number = 4
	assert_eq(TurnStrip.resolve_text(state), "")
	state.round_number = 5
	assert_eq(TurnStrip.resolve_text(state), "Resolve in 2")
	state.round_number = 9
	assert_eq(TurnStrip.resolve_text(state), "Resolve +3")


func test_the_strip_starts_from_the_unit_shown_acting_and_marks_the_selected_one() -> void:
	var state := TestBattles.from_text(["B.K.R"])
	var strip := TurnStrip.new()
	add_child_autofree(strip)
	strip.show_order(state, 0, 2)
	assert_eq(strip.acting_id, 2)
	var names: Array = strip.get_children().map(func(child: Node) -> String:
		return String(child.name) if child is Button else (child as Label).text)
	var then: String = TurnStrip.CHEVRON
	assert_eq(names, ["Turn_2", then, "Turn_0", then, "Turn_1"],
		"the hero acting on screen first, then the others round the order, a chevron between each two")
	assert_eq(strip.chip_texts().size(), 3, "traces see only the chips")
	strip.set_selected(1)
	assert_eq(strip.selected_id, 1)
	var selected := strip.get_node("Turn_1") as Button
	var rim: Color = (selected.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color
	assert_eq(rim, TurnStrip.SELECTED_RIM, "the selected chip has the cool-blue rim")
	var acting := strip.get_node("Turn_2") as Button
	assert_eq((acting.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color, TurnStrip.ACTING_RIM)
	strip.set_selected(-1)
	assert_ne((selected.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color, TurnStrip.SELECTED_RIM,
		"and loses it when nothing is selected")


func test_tapping_a_strip_chip_reports_its_unit() -> void:
	var state := TestBattles.from_text(["B.K"])
	var strip := TurnStrip.new()
	add_child_autofree(strip)
	strip.show_order(state, 0, 0)
	watch_signals(strip)
	(strip.get_node("Turn_1") as Button).pressed.emit()
	assert_signal_emitted_with_parameters(strip, "unit_tapped", [1])


func test_every_unit_has_a_portrait() -> void:
	for unit: String in ["archmage", "knight", "ranger", "cleric"]:
		var def := load("res://data/units/%s.tres" % unit) as UnitDef
		assert_not_null(def.portrait, "%s has a portrait for the turn strip" % unit)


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
