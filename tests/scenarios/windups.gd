extends Scenario
## Wind-ups in play: a hero declares one, its tiles light up, and the boss either steps off or
## pushes the hero with Force Wave to cancel it.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_start_party", [["ranger", "knight"]])
	await ctx.wait_frames(2)
	ctx.call_scene(&"debug_place_unit", [0, 3, 2])
	ctx.call_scene(&"debug_place_unit", [1, 3, 7])
	ctx.call_scene(&"debug_place_unit", [2, 6, 9])
	await ctx.wait_frames(2)
	# Whether the AI winds up depends on its AP and the position (with 5 AP the Ranger shoots
	# twice), so the heroes pass and the Ranger's Aimed Shot is staged: this is about the screen.
	ctx.call_scene(&"debug_set_hero_ai", [false])
	await _end_turn(ctx)
	ctx.call_scene(&"debug_windup", [1, "aimed_shot", 3, 2])
	await ctx.wait_frames(2)
	var declared: Dictionary = ctx.state()
	var windups: Array = declared.get("windups")
	await ctx.step("the heroes have acted")
	ctx.expect(windups.size() >= 1, "a hero declared a wind-up")
	if windups.is_empty():
		return
	var first: Dictionary = windups[0]
	ctx.expect((first.get("tiles") as Array).size() > 0, "and it marks tiles (%s)" % first.get("ability"))
	ctx.expect((declared.get("hint") as String).contains("red tiles"), "the hint explains the red tiles")
	ctx.expect_eq(declared.get("turn_owner"), "boss", "it is the boss's turn")
	ctx.expect_eq((declared.get("feel") as Dictionary).get("mood"), "danger", "the music turns to dread")
	await ctx.step("wind-up marked")

	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(buttons.has("Ability_force_wave"), "the boss has a Force Wave button")
	var wave: Array = buttons["Ability_force_wave"]["size"]
	ctx.expect(float(wave[0]) >= 48.0 and float(wave[1]) >= 48.0, "it is at least 48 px")
	await ctx.step("force wave button on the bar")

	# Step into the marked lane, then Force Wave the Ranger out of it.
	await _tap_cell(ctx, 3, 4)
	await _tap_cell(ctx, 3, 4)
	await _idle(ctx)
	ctx.expect_eq(_unit(ctx.state(), 0).get("cell"), [3, 4], "the boss walked into the lane")
	await _tap_button(ctx, "Ability_force_wave")
	await _tap_cell(ctx, 3, 7)
	var preview: Dictionary = ctx.state()
	ctx.expect_eq(preview.get("input_state"), "CAST_PREVIEW", "the wave is previewed")
	ctx.expect((preview.get("hint") as String).contains("wind-up cancelled"), "and says it cancels the wind-up")
	await ctx.step("force wave previewed")
	await _tap_cell(ctx, 3, 7)
	await _idle(ctx)
	var after: Dictionary = ctx.state()
	ctx.expect_eq((after.get("windups") as Array).size(), 0, "the wind-up is gone")
	ctx.expect_eq((after.get("feel") as Dictionary).get("mood"), "plan", "and the dread with it")
	ctx.expect(_unit(after, 1).get("cell")[1] > 7, "the Ranger was pushed back")
	ctx.expect_eq(_unit(after, 0).get("hp"), _unit(declared, 0).get("hp"), "and the boss was not hit")
	await ctx.step("wind-up cancelled")


func _end_turn(ctx: ScenarioContext) -> void:
	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)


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
