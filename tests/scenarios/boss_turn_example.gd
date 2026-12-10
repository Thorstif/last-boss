extends Scenario
## The boss's turn as a player plays it: the boss acts first, picks a spell with its button,
## aims it at a tile, and casting spends action points. Each `await ctx.step(...)` becomes one row
## in summary.md and one screenshot. Copy this to start a new flow scenario.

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

	# Select the first big spell through its button, tapped like a finger would.
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons["Ability_fireball"]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)
	ctx.expect_eq(ctx.state().get("selected_ability"), "fireball", "the spell is armed")
	await ctx.step("ability 1 selected")

	# Tap a target cell (debug_cell_to_window gives window pixels, so nothing is hard-coded),
	# then tap it again to confirm: every cast is preview first, commit second.
	var target: Variant = ctx.call_scene(&"debug_cell_to_window", [5, 3])
	ctx.expect(target is Vector2, "the target cell maps to a screen position")
	if target is Vector2:
		await ctx.tap(target)
		await ctx.wait_frames(2)
		await ctx.tap(target)
	await ctx.wait_until(
		func() -> bool: return not bool(ctx.state().get("animating", false)), "cast animation finished"
	)
	var after := ctx.state()
	ctx.expect(int(after.get("boss_ap", 0)) < int(before.get("boss_ap", 0)), "casting spent action points")
	await ctx.step("ability cast at 5,3")
