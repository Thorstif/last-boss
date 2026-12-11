extends Scenario
## Phase 6 item 10: win a fight, choose one of three offered upgrades, and see it in the next fight.
## Which three are offered is seeded; the effect checks cover the upgrades with a visible effect.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
const RING: Array[Vector2i] = [Vector2i(3, 2), Vector2i(5, 2)]


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	await ctx.wait_frames(2)
	for unit: Dictionary in ctx.state().get("units", []):
		if unit.get("team") == 1:
			var slot: int = unit.get("id") - 1
			ctx.call_scene(&"debug_place_unit", [unit.get("id"), RING[slot].x, RING[slot].y, 3])
	await _tap_button(ctx, "Ability_frost_nova")
	await _tap_button(ctx, "Ability_frost_nova")
	await _idle(ctx)
	var won: Dictionary = ctx.state()
	ctx.expect_eq(won.get("winner"), "boss", "fight 1 is won")
	var offer: Array = won.get("offer")
	ctx.expect_eq(offer.size(), 3, "three upgrades are offered")
	ctx.expect((won.get("hint") as String).contains("Choose an upgrade"), "the HUD asks for a choice")
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	for id: String in offer:
		var size: Array = buttons["Upgrade_" + id]["size"]
		ctx.expect(float(size[0]) >= 48.0 and float(size[1]) >= 48.0, "Upgrade_%s is at least 48 px" % id)
	ctx.expect(buttons["EndTurnButton"]["disabled"], "Next fight is locked until a choice is made")
	ctx.expect(not buttons.has("Ability_fireball"), "the spell buttons make way for the offer")
	await ctx.step("three upgrades offered")

	var chosen: String = offer[0]
	await _tap_button(ctx, "Upgrade_%s" % chosen)
	var picked: Dictionary = ctx.state()
	ctx.expect_eq(picked.get("upgrades"), [chosen], "the upgrade is owned")
	ctx.expect_eq((picked.get("offer") as Array).size(), 0, "the offer is gone")
	buttons = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(not buttons["EndTurnButton"]["disabled"], "Next fight is open")
	ctx.expect(buttons.has("Ability_fireball"), "the spells are back")
	await ctx.step("upgrade %s taken" % chosen)

	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)
	var next: Dictionary = ctx.state()
	ctx.expect_eq(next.get("encounter"), 2, "fight 2 begins")
	buttons = ctx.call_scene(&"debug_buttons", [])
	match chosen:
		"deep_reserves":
			ctx.expect_eq(next.get("boss_ap"), 7, "Deep Reserves: 7 AP a turn")
		"overcharge":
			ctx.expect((buttons["Ability_arcane_bolt"]["text"] as String).contains("3 AP"), "Overcharge: Bolt costs 3")
		"vitality":
			ctx.expect(((next.get("units") as Array)[0]["label"] as String).ends_with("/75"), "Vitality: 75 maximum health")
	await ctx.step("fight 2 with %s" % chosen)


func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish")


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)
	if button == "EndTurnButton" and ctx.state().get("confirm_end", false):
		await ctx.tap(Vector2(centre[0], centre[1]))  # confirm losing the spare AP
		await ctx.wait_frames(2)
