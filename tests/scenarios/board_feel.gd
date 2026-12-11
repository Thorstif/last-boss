extends Scenario
## Game feel between the big moments: the aiming preview on health bars (with a skull for a
## kill), refused taps (a spell on cooldown, a tile out of reach), statuses drawn on the board
## and the Taunt tether, the room warming as Resolve builds, and a multi-kill callout followed by
## the victory stamp.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.call_scene(&"debug_start_party", [["knight", "ranger", "cleric"]])
	await ctx.wait_frames(2)
	await _idle(ctx)
	ctx.call_scene(&"debug_place_unit", [0, 4, 1])
	ctx.call_scene(&"debug_place_unit", [1, 4, 4])
	ctx.call_scene(&"debug_place_unit", [2, 7, 1])
	ctx.call_scene(&"debug_place_unit", [3, 5, 4, 2])
	await ctx.wait_frames(2)

	# Aim a Fireball at the Knight and Cleric: their bars show what they would lose.
	await _tap_button(ctx, "Ability_fireball")
	await _tap_cell(ctx, 4, 4)
	await ctx.wait_seconds(0.2)
	var preview: Dictionary = ctx.state().get("hit_preview", {})
	ctx.expect((preview.get("1", "") as String).begins_with("-"), "the Knight's bar shows the hit (%s)" % [preview])
	ctx.expect((preview.get("3", "") as String).ends_with("KO"), "the Cleric's shows a skull: it would die")
	ctx.expect(not preview.has("2"), "the Ranger is out of it")
	await ctx.step("fireball aimed, bars preview")
	await _tap_cell(ctx, 4, 4)
	await _idle(ctx)
	ctx.expect_eq(ctx.state().get("hit_preview"), {}, "the preview goes once cast")

	# Fireball is cooling down now: tapping it says why and wiggles.
	await _tap_button(ctx, "Ability_fireball")
	ctx.expect((ctx.state().get("refused") as String).contains("recharges"), "a refused spell says why")
	ctx.expect((ctx.state().get("hint") as String).contains("recharges"), "in the hint panel")
	await ctx.wait_seconds(0.08)
	await ctx.step("refused spell wiggles")

	# A tile out of reach: a red cross.
	await _tap_cell(ctx, 1, 9)
	ctx.expect_eq(ctx.state().get("refused"), "Out of reach", "a refused tile is marked")
	await ctx.wait_seconds(0.1)
	await ctx.step("refused tile cross")

	# Statuses on the board, and the Knight's taunt tethered to the boss.
	ctx.call_scene(&"debug_add_status", [1, "burning", 2])
	ctx.call_scene(&"debug_add_status", [1, "chilled", 2])
	ctx.call_scene(&"debug_add_status", [2, "stunned", 1])
	ctx.call_scene(&"debug_add_status", [0, "taunted", 1, 1])
	await ctx.wait_seconds(0.6)
	var effects: Dictionary = ctx.state().get("effects", {})
	ctx.expect_eq(effects.get("1"), ["burning", "chilled"], "embers and frost on the Knight")
	ctx.expect_eq(effects.get("2"), ["stunned"], "stars over the Ranger")
	ctx.expect_eq(ctx.state().get("tethers"), [[0, 1]], "the boss is tethered to the Knight")
	await ctx.step("statuses and taunt tether")

	# Deep into Resolve: the room warms and darkens at the edges.
	ctx.call_scene(&"debug_set_round", [10])
	await ctx.wait_seconds(ScreenGrade.TENSION_SECONDS + 0.2)
	ctx.expect(float(ctx.state().get("grade", {}).get("tension", 0.0)) > 0.5, "the room is tense")
	await ctx.step("resolve tension")

	# Two heroes at 1 health beside the boss: one Frost Nova, a double kill, and the win.
	ctx.call_scene(&"debug_place_unit", [1, 3, 2, 1])
	ctx.call_scene(&"debug_place_unit", [2, 5, 2, 1])
	await ctx.wait_frames(2)
	await _tap_button(ctx, "Ability_frost_nova")
	await _tap_button(ctx, "Ability_frost_nova")
	await ctx.wait_until(func() -> bool: return _cue_starting(ctx, "callout:"), "the callout")
	ctx.expect((ctx.state().get("cues") as Array).has("callout:Double kill!"), "a double kill is called out")
	await ctx.wait_seconds(0.25)
	await ctx.step("double kill")
	await ctx.wait_until(func() -> bool: return _cue_starting(ctx, "victory"), "the victory")
	await ctx.wait_seconds(0.5)
	ctx.expect_eq(ctx.state().get("banner"), "Victory!", "the result is stamped")
	await ctx.step("victory")
	await _idle(ctx)
	ctx.expect_eq(ctx.state().get("winner"), "boss", "the boss won")
	ctx.expect_eq(ctx.state().get("grade", {}).get("grey"), 0.0, "a win keeps the colour")


func _cue_starting(ctx: ScenarioContext, prefix: String) -> bool:
	for cue: String in ctx.state().get("cues", []):
		if cue.begins_with(prefix):
			return true
	return false


func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish")


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	await ctx.tap(ctx.call_scene(&"debug_cell_to_window", [x, y]))
	await ctx.wait_frames(2)
