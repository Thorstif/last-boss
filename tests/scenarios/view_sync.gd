extends Scenario
## The debug-build view check: after real fights (moves, pushes, kills, the heroes' turns), every
## unit drawn matches the state. A mismatch is logged as an error, which fails this scenario.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	await ctx.wait_frames(2)
	for turn: int in 4:
		await _cast_anything(ctx)
		await _tap_button(ctx, "EndTurnButton")
		var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
		if buttons.has("EndTurnButton") and String(buttons["EndTurnButton"]["text"]).begins_with("Lose"):
			await _tap_button(ctx, "EndTurnButton")
		await _idle(ctx)
		if ctx.state().get("over", false):
			break
	ctx.expect(ctx.state().get("round") >= 2, "several rounds were played")
	await ctx.step("after several rounds")


## Casts the first spell that has a target, preferring the hero nearest the boss.
func _cast_anything(ctx: ScenarioContext) -> void:
	for spell: String in ["Ability_fireball", "Ability_force_wave", "Ability_arcane_bolt"]:
		var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
		if not buttons.has(spell) or buttons[spell]["disabled"]:
			continue
		for unit: Dictionary in ctx.state().get("units", []):
			if unit.get("team") != 1 or unit.get("hp", 0) <= 0:
				continue
			await _tap_button(ctx, spell)
			var cell: Array = unit.get("cell")
			await _tap_cell(ctx, cell[0], cell[1])
			if ctx.state().get("input_state") == "CAST_PREVIEW":
				await _tap_cell(ctx, cell[0], cell[1])
				await _idle(ctx)
				return
			await _tap_button(ctx, "CancelButton")


func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish")


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	if not buttons.has(button):
		return
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	await ctx.tap(ctx.call_scene(&"debug_cell_to_window", [x, y]))
	await ctx.wait_frames(2)
