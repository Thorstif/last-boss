extends Scenario
## Phase 6 item 6: turns. The party and the boss act in initiative order (Ranger 14, Archmage 12,
## Knight 10, Cleric 8). Heroes pass for now, so ending the boss's turn runs the rest of the
## round and lands back on the boss in the next one, with unspent AP banked (cap 2).

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_start_party", [["knight", "ranger", "cleric"]])
	await ctx.wait_frames(2)
	var first: Dictionary = ctx.state()
	ctx.expect_eq((first.get("units") as Array).size(), 4, "the boss and three heroes are on the board")
	ctx.expect_eq(first.get("turn_order"), [2, 0, 1, 3], "Ranger, Archmage, Knight, Cleric")
	ctx.expect_eq(first.get("round"), 1, "round 1")
	ctx.expect_eq(first.get("turn_owner"), "boss", "the Ranger's turn passed straight to the boss")
	ctx.expect_eq(first.get("boss_ap"), 6, "boss starts with 6 AP")
	await ctx.step("round 1, the boss to act")

	var goal: Vector2i = _free_tile(first, [Vector2i(1, 2), Vector2i(7, 2), Vector2i(1, 1), Vector2i(7, 1)])
	await _tap_cell(ctx, goal.x, goal.y)
	await _tap_cell(ctx, goal.x, goal.y)
	await _wait_idle(ctx)
	ctx.expect_eq(ctx.state().get("boss_ap"), 3, "the 3-step move cost 3 AP")

	await _tap_button(ctx, "EndTurnButton")
	await _wait_idle(ctx)
	var second: Dictionary = ctx.state()
	ctx.expect_eq(second.get("round"), 2, "the whole round ran: round 2 begins")
	ctx.expect_eq(second.get("turn_owner"), "boss", "back to the boss")
	ctx.expect_eq(second.get("boss_ap"), 8, "6 new AP plus 2 banked from the 3 left over")
	ctx.expect_eq((second.get("ap") as Dictionary).get("move_pool"), 0, "free steps do not carry over")
	await ctx.step("round 2, banked AP")

	await _tap_button(ctx, "EndTurnButton")
	await _wait_idle(ctx)
	var third: Dictionary = ctx.state()
	ctx.expect_eq(third.get("round"), 3, "round 3")
	ctx.expect_eq(third.get("boss_ap"), 8, "the bank is capped at 2, so 8 again, never 14")
	await ctx.step("round 3, the bank is capped")


func _wait_idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") == "IDLE", "input to unlock")


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	var pos: Vector2 = ctx.call_scene(&"debug_cell_to_window", [x, y])
	await ctx.tap(pos)
	await ctx.wait_frames(2)


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)
	if button == "EndTurnButton" and ctx.state().get("confirm_end", false):
		await ctx.tap(Vector2(centre[0], centre[1]))  # confirm losing the spare AP
		await ctx.wait_frames(2)


## The first of `options` (all three steps from the throne, so 2 AP) that no unit stands on.
func _free_tile(state: Dictionary, options: Array[Vector2i]) -> Vector2i:
	for option: Vector2i in options:
		var taken: bool = false
		for unit: Dictionary in state.get("units", []):
			if unit.get("hp") > 0 and unit.get("cell") == [option.x, option.y]:
				taken = true
		if not taken:
			return option
	return options[0]
