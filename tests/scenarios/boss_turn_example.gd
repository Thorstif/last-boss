extends Scenario
## TEMPLATE for a flow scenario: copy it, rename it, replace the TODOs.
## Each `await ctx.step(...)` becomes one row in summary.md and one screenshot.
## Until the battle scene exists, this scenario reports SKIP.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	if not ResourceLoader.exists(BATTLE_SCENE):
		ctx.skip("%s not built yet" % BATTLE_SCENE)
		return

	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.expect(battle.has_method(&"debug_state"), "battle root implements debug_state()")
	var before := ctx.state()
	ctx.expect_eq(before.get("turn_owner"), "boss", "the boss acts first")
	await ctx.step("battle loaded")

	# TODO: select the wizard's first ability through the same input a player uses.
	await ctx.press_action(&"ability_1")
	await ctx.step("ability 1 selected")

	# TODO: tap a target cell. Expose a debug helper on the battle root that maps a
	# grid cell to window pixels, so scenarios never hard-code screen positions.
	var target: Variant = ctx.call_scene(&"debug_cell_to_screen", [5, 3])
	if target is Vector2:
		await ctx.tap(target)
	await ctx.wait_until(
		func() -> bool: return not bool(ctx.state().get("animating", false)), "cast animation finished"
	)
	var after := ctx.state()
	ctx.expect(int(after.get("boss_ap", 0)) < int(before.get("boss_ap", 0)), "casting spent action points")
	await ctx.step("ability cast at 5,3")
