extends Scenario
## The lair keeps score: heroes the boss kills leave their gear where they fell, and it stays all
## run. Two fights are won with Frost Nova (once by the throne, once mid-room), then fight 3 is
## looked at three ways to judge whether the board still reads: as it stands (the boss's reach
## showing), with a hero's threat shown, and with a Fireball aimed into the pile.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_forget_legends", [])
	await _idle(ctx)
	ctx.expect_eq(ctx.state().get("trophies"), 0, "a fresh run's floor is bare")
	await _win_with_nova(ctx, Vector2i(4, 2))
	ctx.expect_eq(ctx.state().get("trophies"), 2, "fight 1's two heroes left their gear")
	await _take_first_upgrade(ctx)
	await _win_with_nova(ctx, Vector2i(4, 6))
	var after_two: int = ctx.state().get("trophies")
	ctx.expect(after_two >= 4, "fight 2's heroes add to the pile (%d)" % after_two)
	await _take_first_upgrade(ctx)

	# Fight 3: the pile is still there, under a new party.
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.expect_eq(ctx.state().get("trophies"), after_two, "the pile carries into the next fight")
	ctx.call_scene(&"debug_place_unit", [0, 4, 2])
	var heroes: Array = (ctx.state().get("units") as Array).filter(func(u: Dictionary) -> bool: return u["team"] == 1)
	var spots: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 6), Vector2i(4, 7), Vector2i(6, 2)]
	for index: int in heroes.size():
		ctx.call_scene(&"debug_place_unit", [heroes[index]["id"], spots[index].x, spots[index].y])
	await ctx.wait_frames(3)
	await ctx.step("fight 3 among the trophies")
	await ctx.wait_seconds(0.8)  # the fresh upgrade's flight and flash
	await _tap_cell(ctx, 3, 3)
	ctx.expect(ctx.state().get("inspected") > 0, "a hero is inspected")
	await ctx.step("a hero's threat over the trophies")
	await _tap_cell(ctx, 3, 3)
	await _tap_button(ctx, "Ability_fireball")
	await _tap_cell(ctx, 3, 3)
	await ctx.wait_seconds(0.2)
	ctx.expect_eq(ctx.state().get("input_state"), "CAST_PREVIEW", "the Fireball is aimed")
	await ctx.step("fireball aimed into the pile")


func _win_with_nova(ctx: ScenarioContext, throne: Vector2i) -> void:
	ctx.call_scene(&"debug_place_unit", [0, throne.x, throne.y])
	var ring: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]
	var slot: int = 0
	for unit: Dictionary in ctx.state().get("units", []):
		if unit["team"] == 1 and unit["hp"] > 0:
			var at: Vector2i = throne + ring[slot]
			ctx.call_scene(&"debug_place_unit", [unit["id"], at.x, at.y, 2])
			slot += 1
	await ctx.wait_frames(2)
	await _tap_button(ctx, "Ability_frost_nova")
	await _tap_button(ctx, "Ability_frost_nova")
	await _idle(ctx)
	ctx.expect_eq(ctx.state().get("winner"), "boss", "the Nova wins the fight")


func _take_first_upgrade(ctx: ScenarioContext) -> void:
	await ctx.wait_seconds(0.5)
	var card: String = "Upgrade_%s" % ctx.state().get("offer")[0]
	await _tap_button(ctx, card)
	await _tap_button(ctx, card)
	await _idle(ctx)


func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish", 10.0)


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	if not buttons.has(button):
		ctx.expect(false, "button %s is on screen" % button)
		return
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	await ctx.tap(ctx.call_scene(&"debug_cell_to_window", [x, y]))
	await ctx.wait_frames(2)
