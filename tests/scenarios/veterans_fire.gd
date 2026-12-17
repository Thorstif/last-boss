extends Scenario
## The finale's veterans (gold labels, Shield Wall), the boss's Arcane Ward shield, and
## Lingering Flames leaving burning ground that is drawn on the board.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.call_scene(&"debug_jump", [5, ["lingering_flames", "arcane_ward"]])
	await ctx.wait_frames(2)
	await _idle(ctx)
	var start: Dictionary = ctx.state()
	var traits: Array = []
	for unit: Dictionary in start.get("units"):
		if unit.get("team") == 1:
			traits.append(unit.get("trait"))
	ctx.expect_eq(traits.size(), 4, "four heroes in the finale")
	ctx.expect(not traits.has(""), "each one a veteran (%s)" % [traits])
	var boss: Dictionary = _unit(start, 0)
	ctx.expect_eq(boss.get("shield"), 4, "Arcane Ward shields the boss")
	ctx.expect((boss.get("label") as String).contains("Shield 4"), "and its label says so")
	await ctx.step("veterans and a warded boss")

	var target: Dictionary = _unit(start, 1)
	ctx.call_scene(&"debug_place_unit", [0, 3, 2])
	ctx.call_scene(&"debug_place_unit", [target.get("id"), 3, 5])
	await ctx.wait_frames(2)
	await _tap_button(ctx, "Ability_fireball")
	await _tap_cell(ctx, 3, 5)
	await _tap_cell(ctx, 3, 5)
	await _idle(ctx)
	var after: Dictionary = ctx.state()
	ctx.expect_eq((after.get("ground") as Array).size(), 8, "Lingering Flames left a 3x3 of fire, less the pillar")
	await ctx.step("burning ground")

	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)
	ctx.expect_eq(ctx.state().get("turn_owner"), "boss", "back to the boss")
	await ctx.step("next boss turn")

	# The fullest top bar: the boss and four veterans on their own row under the fight, the round,
	# the Resolve counter and the speed button.
	ctx.call_scene(&"debug_set_round", [8])
	await ctx.wait_frames(3)
	var strip: Array = ctx.state().get("turn_strip")
	ctx.expect_eq(strip.size(), 5, "five chips (%s)" % [strip])
	ctx.expect((ctx.state().get("hint") as String).contains("Resolve +2"), "and the Resolve counter in the header")
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var speed: Dictionary = buttons["SpeedButton"]
	var speed_right: float = float(speed["center"][0]) + float(speed["size"][0]) * 0.5
	var speed_bottom: float = float(speed["center"][1]) + float(speed["size"][1]) * 0.5
	var right: float = 0.0
	var top: float = INF
	for name: String in buttons:
		if name.begins_with("Turn_"):
			right = maxf(right, float(buttons[name]["center"][0]) + float(buttons[name]["size"][0]) * 0.5)
			top = minf(top, float(buttons[name]["center"][1]) - float(buttons[name]["size"][1]) * 0.5)
	ctx.expect(right <= speed_right + 1.0, "the chips fit inside the top bar (%d <= %d)" % [right, speed_right])
	ctx.expect(top >= speed_bottom, "on a row under the speed button (%d >= %d)" % [top, speed_bottom])
	await ctx.step("full turn strip")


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


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	await ctx.tap(ctx.call_scene(&"debug_cell_to_window", [x, y]))
	await ctx.wait_frames(2)


func _unit(state: Dictionary, id: int) -> Dictionary:
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == id:
			return unit
	return {}
