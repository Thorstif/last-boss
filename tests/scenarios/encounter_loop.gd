extends Scenario
## Phase 6 item 9: a whole seeded run. The boss wins all six fights (the heroes are staged next to
## it at 3 health and one Frost Nova ends each), health carries over with a 30% heal, the last win
## completes the run, a New run starts over, and a boss death ends a run in defeat.
## Fixed seed, so the parties drawn are the same every time.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
## Tiles around the throne where heroes are staged, all inside one Frost Nova.
const RING: Array[Vector2i] = [
	Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(3, 2),
	Vector2i(5, 2), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3),
]


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	await ctx.wait_frames(2)
	var first: Dictionary = ctx.state()
	ctx.expect_eq(first.get("encounter"), 1, "the run starts at fight 1")
	ctx.expect_eq(first.get("encounters"), 6, "of 6")
	ctx.expect_eq((first.get("units") as Array).size(), 3, "the opener is the Knight and the Ranger")
	await ctx.step("fight 1 begins")

	var carried: int = 60
	for fight: int in range(1, 7):
		ctx.expect_eq(ctx.state().get("encounter"), fight, "now in fight %d" % fight)
		if fight > 1:
			var heroes: int = (ctx.state().get("units") as Array).size() - 1
			ctx.expect(heroes >= 2 and heroes <= 4, "fight %d has a party of %d" % [fight, heroes])
		await _win_with_nova(ctx, fight)
		var won: Dictionary = ctx.state()
		ctx.expect_eq(won.get("winner"), "boss", "fight %d is won" % fight)
		ctx.expect(won.get("over"), "the encounter is over")
		if fight < 6:
			ctx.expect_eq(won.get("run_outcome"), "CONTINUE", "the run goes on after fight %d" % fight)
			ctx.expect(
				won.get("boss_carry") >= _boss_hp(won),
				"the boss carries %d, healed from %d" % [won.get("boss_carry"), _boss_hp(won)])
			var offer: Array = won.get("offer")
			ctx.expect_eq(offer.size(), 3, "three upgrades are offered after fight %d" % fight)
			ctx.expect(won.get("picking"), "the pick screen is up")
			await ctx.wait_seconds(0.5)  # the cards deal in
			await ctx.step("fight %d won, upgrades offered" % fight)
			await _tap_button(ctx, "Upgrade_%s" % offer[0])
			ctx.expect_eq((ctx.state().get("upgrades") as Array).size(), fight - 1, "a first tap only selects")
			await _tap_button(ctx, "Upgrade_%s" % offer[0])
			carried = ctx.state().get("boss_carry")  # Vitality raises it as it is taken
			ctx.expect_eq((ctx.state().get("upgrades") as Array).size(), fight, "%d upgrades owned" % fight)
			await _idle(ctx)
			var next: Dictionary = ctx.state()
			ctx.expect_eq(next.get("boss_carry"), carried, "fight %d starts from the carried health" % (fight + 1))
			ctx.expect(_boss_hp(next) <= carried, "less any damage the heroes' opening turns dealt")
		else:
			ctx.expect_eq(won.get("run_outcome"), "RUN_WON", "the last win wins the run")
			ctx.expect((won.get("hint") as String).contains("Run won"), "and the HUD says so")
			var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
			ctx.expect_eq(buttons["EndTurnButton"]["text"], "New run", "the button offers a new run")
			ctx.expect((won.get("summary") as String).begins_with("Run won!"), "the summary card is up")
			ctx.expect(buttons.has("CopyLogButton"), "with a Copy run log button")
			var log: Dictionary = won.get("log")
			ctx.expect_eq((log.get("encounters") as Array).size(), 6, "the log holds all six fights")
			ctx.expect_eq((log.get("offers") as Array).size(), 5, "and the five picks")
			var record: Dictionary = log.get("last_battle", {})
			ctx.expect((record.get("commands", []) as Array).size() > 0, "and the last fight's replay record")
			if buttons.has("CopyLogButton"):
				var copy: Array = buttons["CopyLogButton"]["center"]
				await ctx.tap(Vector2(copy[0], copy[1]))
				await ctx.wait_frames(2)
				var after: Dictionary = ctx.call_scene(&"debug_buttons", [])
				ctx.expect((after["CopyLogButton"]["text"] as String).begins_with("Copied"), "copying confirms")
			await ctx.step("the run is won")

	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)
	var again: Dictionary = ctx.state()
	ctx.expect_eq(again.get("encounter"), 1, "a new run starts at fight 1")
	ctx.expect_eq(again.get("boss_carry"), 60, "with a healthy boss")
	ctx.expect(not again.get("over"), "and a live battle")

	# Defeat: leave the boss on 1 health with the Knight beside it, and pass.
	ctx.call_scene(&"debug_place_unit", [0, 4, 2, 1])
	ctx.call_scene(&"debug_place_unit", [1, 4, 3])
	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)
	var lost: Dictionary = ctx.state()
	ctx.expect_eq(lost.get("winner"), "heroes", "the heroes kill a boss on 1 health")
	ctx.expect_eq(lost.get("run_outcome"), "RUN_LOST", "the run is lost")
	ctx.expect((lost.get("hint") as String).contains("Defeat"), "and the HUD says so")
	ctx.expect((lost.get("summary") as String).begins_with("Defeated in fight 1"), "the summary says where")
	await ctx.step("defeat")
	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)
	ctx.expect_eq(ctx.state().get("encounter"), 1, "after a defeat a new run begins")
	ctx.expect_eq(ctx.state().get("summary"), "", "and the summary card is gone")
	await ctx.step("a new run")


## Stage every hero beside the boss on 3 health and cast Frost Nova (3 damage to all) to win.
func _win_with_nova(ctx: ScenarioContext, fight: int) -> void:
	var state: Dictionary = ctx.state()
	var slot: int = 0
	for unit: Dictionary in state.get("units", []):
		if unit.get("team") == 1:
			ctx.call_scene(&"debug_place_unit", [unit.get("id"), RING[slot].x, RING[slot].y, 3])
			slot += 1
	ctx.call_scene(&"debug_place_unit", [0, 4, 2])
	await ctx.wait_frames(2)
	await _tap_button(ctx, "Ability_frost_nova")
	ctx.expect_eq(ctx.state().get("input_state"), "CAST_PREVIEW", "fight %d: Nova previews" % fight)
	await _tap_button(ctx, "Ability_frost_nova")
	await _idle(ctx)


func _boss_hp(state: Dictionary) -> int:
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == 0:
			return unit.get("hp")
	return -1


## A Nova killing a party of four plays every fall, a callout and the victory: give it time.
func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish", 10.0)


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)
	if button == "EndTurnButton" and ctx.state().get("confirm_end", false):
		await ctx.tap(Vector2(centre[0], centre[1]))  # confirm losing the spare AP
		await ctx.wait_frames(2)
