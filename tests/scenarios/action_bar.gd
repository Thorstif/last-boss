extends Scenario
## Phase 6 item 5: the touch action bar. Every button is at least 48 real pixels each way
## (run at RES=390x844, the phone-portrait size), Cancel is live only while a move is
## previewed, and it throws the preview away without spending anything.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
const MIN_TAP_PIXELS: float = 48.0


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	await ctx.wait_frames(2)
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(buttons.size() >= 2, "the bar has its buttons")
	for key: String in buttons:
		var size: Array = buttons[key]["size"]
		ctx.expect(
			float(size[0]) >= MIN_TAP_PIXELS and float(size[1]) >= MIN_TAP_PIXELS,
			"%s is %.0f x %.0f px, want at least %.0f each way" % [key, size[0], size[1], MIN_TAP_PIXELS])
	ctx.expect(buttons["CancelButton"]["disabled"], "Cancel is off with nothing to cancel")
	await ctx.step("action bar at rest")

	var target: Vector2 = ctx.call_scene(&"debug_cell_to_window", [6, 2])
	await ctx.tap(target)
	await ctx.wait_frames(2)
	ctx.expect_eq(ctx.state().get("input_state"), "MOVE_PREVIEW", "a tap on a reachable tile previews")
	buttons = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(not buttons["CancelButton"]["disabled"], "Cancel turns on during a preview")
	await ctx.step("move preview with Cancel enabled")

	var centre: Array = buttons["CancelButton"]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)
	var after: Dictionary = ctx.state()
	ctx.expect_eq(after.get("input_state"), "IDLE", "Cancel returns to idle")
	ctx.expect_eq((after.get("preview") as Array).size(), 0, "the preview is gone")
	ctx.expect_eq(after.get("boss_ap"), 6, "cancelling spent nothing")
	ctx.expect_eq(_boss_cell(after), [4, 2], "the boss did not move")
	buttons = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(buttons["CancelButton"]["disabled"], "Cancel is off again")
	await ctx.step("cancelled")


func _boss_cell(state: Dictionary) -> Array:
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == 0:
			return unit.get("cell")
	return []
