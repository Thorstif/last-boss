extends Scenario
## The battle's information on demand: the turn-order strip, tapping a hero for its card and
## threat range, long-pressing a spell for its tooltip, End turn asking before AP is thrown away,
## and a once-only hint.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_reset_hints", [])
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.call_scene(&"debug_start_party", [["knight", "ranger"]])
	await ctx.wait_frames(2)
	await _idle(ctx)
	ctx.call_scene(&"debug_place_unit", [0, 4, 2])
	ctx.call_scene(&"debug_place_unit", [1, 3, 6])
	ctx.call_scene(&"debug_place_unit", [2, 4, 6])
	await ctx.wait_frames(2)
	var start: Dictionary = ctx.state()
	var strip: Array = start.get("turn_strip")
	ctx.expect_eq(strip.size(), 3, "the strip shows all three units (%s)" % [strip])
	ctx.expect_eq(strip[0] if not strip.is_empty() else "", "You", "starting with the boss, who acts now")
	await ctx.step("turn strip")

	await _tap_cell(ctx, 3, 6)
	var card: Dictionary = ctx.state()
	ctx.expect_eq(card.get("inspected"), 1, "tapping the Knight inspects it")
	ctx.expect((card.get("hint") as String).contains("Knight 30/30"), "its card shows its health")
	ctx.expect(int(card.get("threat")) > 10, "and its threat range is drawn (%d tiles)" % card.get("threat"))
	ctx.expect_eq(card.get("input_state"), "IDLE", "nothing was armed or moved")
	await ctx.step("hero info card")

	await _tap_cell(ctx, 8, 0)
	ctx.expect_eq(ctx.state().get("inspected"), -1, "tapping elsewhere closes the card")
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons["Ability_fireball"]["center"]
	await ctx.long_press(Vector2(centre[0], centre[1]), 0.8)
	await ctx.wait_frames(3)
	var tip: Dictionary = ctx.state()
	ctx.expect((tip.get("hint") as String).contains("\nFireball: 3 AP, cooldown 2"), "a long-press shows the tooltip")
	ctx.expect_eq(tip.get("selected_ability"), "", "and does not arm the spell")
	await ctx.step("ability tooltip")

	await _tap_button(ctx, "EndTurnButton")
	var asking: Dictionary = ctx.state()
	ctx.expect(asking.get("confirm_end"), "End turn with 6 AP asks first")
	ctx.expect_eq(asking.get("turn_owner"), "boss", "and the turn has not ended")
	var labels: Dictionary = ctx.call_scene(&"debug_buttons", [])
	ctx.expect_eq(labels["EndTurnButton"]["text"], "Lose 4 AP?", "the button says what would be lost")
	await ctx.step("end turn asks")

	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)
	var next: Dictionary = ctx.state()
	ctx.expect_eq(next.get("turn_owner"), "boss", "the second tap ended it; back to the boss")
	ctx.expect((next.get("hint") as String).contains("carry into your next turn"), "with a once-only AP hint")
	await ctx.step("once-only hint")

	ctx.call_scene(&"debug_set_round", [5])
	await ctx.wait_frames(2)
	ctx.expect((ctx.state().get("turn_strip") as Array).has("Resolve in 2"), "round 5 warns of Resolve")
	ctx.call_scene(&"debug_set_round", [8])
	await ctx.wait_frames(2)
	var resolve: Array = ctx.state().get("turn_strip")
	ctx.expect(resolve.has("Resolve +2"), "round 8 shows Resolve +2 (%s)" % [resolve])
	await ctx.step("resolve counter")


func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish")


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	await ctx.tap(ctx.call_scene(&"debug_cell_to_window", [x, y]))
	await ctx.wait_frames(2)
