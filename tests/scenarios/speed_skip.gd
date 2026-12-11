extends Scenario
## Pacing hero turns: the speed button cycles 1x, 2x, 3x, and a tap on the board while the heroes'
## turns play out skips straight to the end with every unit where the rules put it.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_start_party", [["knight", "ranger", "cleric"]])
	await ctx.wait_frames(2)
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(buttons.has("SpeedButton"), "there is a speed button")
	var size: Array = buttons["SpeedButton"]["size"]
	ctx.expect(float(size[0]) >= 48.0 and float(size[1]) >= 48.0, "at least 48 px")
	var before: float = ctx.state().get("speed")
	await _tap_button(ctx, "SpeedButton")
	var after: float = ctx.state().get("speed")
	ctx.expect_eq(after, 1.0 + fmod(before, 3.0), "one tap steps the speed (%s -> %s)" % [before, after])
	for _i: int in 2:
		await _tap_button(ctx, "SpeedButton")
	ctx.expect_eq(ctx.state().get("speed"), before, "three taps come back round")
	await ctx.step("speed button")

	await _tap_button(ctx, "EndTurnButton")
	await ctx.wait_frames(3)
	var playing: Dictionary = ctx.state()
	ctx.expect(playing.get("animating"), "the heroes' turns are playing")
	ctx.expect((playing.get("hint") as String).contains("Tap the board to skip"), "and the hint says how to skip")
	await ctx.step("hero turns playing")
	await ctx.tap(ctx.call_scene(&"debug_cell_to_window", [2, 5]))  # mid-board, clear of the HUD
	var start: int = Time.get_ticks_msec()
	await ctx.wait_until(func() -> bool: return not ctx.state().get("animating", true), "the skip to finish", 1.0)
	ctx.expect(Time.get_ticks_msec() - start < 600, "skipping ends the playback at once")
	var done: Dictionary = ctx.state()
	ctx.expect_eq(done.get("turn_owner"), "boss", "it is the boss's turn")
	ctx.expect_eq(done.get("input_state"), "IDLE", "and the boss can act")
	for unit: Dictionary in done.get("units"):
		var caught_up: bool = (unit.get("label") as String).begins_with("%d/" % unit.get("hp"))
		ctx.expect(caught_up, "unit %d's label caught up" % unit.get("id"))
	await ctx.step("skipped")


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)
	if button == "EndTurnButton" and ctx.state().get("confirm_end", false):
		await ctx.tap(Vector2(centre[0], centre[1]))  # confirm losing the spare AP
		await ctx.wait_frames(2)
