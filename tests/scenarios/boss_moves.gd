extends Scenario
## Phase 6 item 4: tap a reachable tile to preview the walk, tap it again to move.
## The boss starts on the throne (4,2) with 6 AP, 2 tiles per AP.
##   3 steps cost 2 AP and leave 1 free step; that step then costs nothing.
## Run at RES=390x844 too.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	await ctx.wait_frames(2)
	var start: Dictionary = ctx.state()
	ctx.expect_eq(start.get("boss_ap"), 6, "boss starts with 6 AP")
	ctx.expect_eq(_boss_cell(start), [4, 2], "boss starts on the throne")
	await ctx.step("boss selected, reachable tiles shown")

	await _tap_cell(ctx, 7, 2)
	var preview: Dictionary = ctx.state()
	ctx.expect_eq(preview.get("input_state"), "MOVE_PREVIEW", "first tap previews")
	ctx.expect_eq((preview.get("preview") as Array).size(), 3, "preview is 3 steps long")
	ctx.expect_eq(preview.get("boss_ap"), 6, "a preview spends nothing")
	await ctx.step("preview of a 3 step walk")

	await _tap_cell(ctx, 7, 2)
	await ctx.wait_until(
		func() -> bool: return not ctx.state().get("animating", true), "move animation to finish")
	var moved: Dictionary = ctx.state()
	ctx.expect_eq(_boss_cell(moved), [7, 2], "boss walked to (7,2)")
	ctx.expect_eq(moved.get("boss_ap"), 4, "3 steps cost 2 AP")
	ctx.expect_eq((moved.get("ap") as Dictionary).get("move_pool"), 1, "one free step left over")
	ctx.expect_eq(moved.get("input_state"), "IDLE", "input is unlocked again")
	_expect_top_bar_on_screen(ctx, battle)
	await ctx.step("boss moved 3 cells")

	await _tap_cell(ctx, 7, 3)
	await _tap_cell(ctx, 7, 3)
	await ctx.wait_until(
		func() -> bool: return not ctx.state().get("animating", true), "second move to finish")
	var spare: Dictionary = ctx.state()
	ctx.expect_eq(_boss_cell(spare), [7, 3], "boss took the spare step")
	ctx.expect_eq(spare.get("boss_ap"), 4, "the spare step was free")
	ctx.expect_eq((spare.get("ap") as Dictionary).get("move_pool"), 0, "pool used up")
	await ctx.step("spare step taken for free")

	# A tap on a wall must not preview anything.
	await _tap_cell(ctx, 0, 0)
	ctx.expect_eq(ctx.state().get("input_state"), "IDLE", "tapping a wall does nothing")


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	var pos: Variant = ctx.call_scene(&"debug_cell_to_window", [x, y])
	if not (pos is Vector2):
		ctx.expect(false, "debug_cell_to_window(%d,%d) returned a Vector2" % [x, y])
		return
	await ctx.tap(pos as Vector2)
	await ctx.wait_frames(2)


func _boss_cell(state: Dictionary) -> Array:
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == 0:
			return unit.get("cell")
	return []



## The longest the top bar gets (a free step left, the Undo hint): still all on screen.
func _expect_top_bar_on_screen(ctx: ScenarioContext, battle: Node) -> void:
	var top: Control = battle.get_node("%TopMargin")
	var screen: Rect2 = top.get_viewport().get_visible_rect().grow(0.5)
	ctx.expect(screen.encloses(top.get_global_rect()),
		"the top bar fits on screen (%s inside %s)" % [top.get_global_rect(), screen])
