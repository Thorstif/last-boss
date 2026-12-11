extends Scenario
## Game feel: a Fireball lobbed and landing (flash, numbers, shake), a Ranger charging a wind-up
## that the boss steps out of ("Dodged!"), the turn banners, and the slow fall of the fight's last
## hero. Several screenshots are taken mid-animation on purpose.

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
	ctx.call_scene(&"debug_place_unit", [3, 5, 4])
	await ctx.wait_frames(2)
	ctx.expect(ctx.state().get("feel", {}).get("shake", false), "screen shake is on by default")
	await ctx.step("staged")

	# Fireball on the Knight and Cleric: lobbed, then a burst, flashes and big numbers.
	await _tap_button(ctx, "Ability_fireball")
	await _tap_cell(ctx, 4, 4)
	await _tap_cell(ctx, 4, 4)
	await ctx.wait_seconds(0.28)
	ctx.expect((ctx.state().get("cues") as Array).has("fx:fireball"), "the Fireball's effect played")
	await ctx.step("fireball in flight")
	await ctx.wait_until(func() -> bool: return _cue_starting(ctx, "hit:"), "the first hit")
	await ctx.step("fireball lands")
	await ctx.wait_seconds(0.12)
	await ctx.step("fireball burst spreads")
	await _idle(ctx)
	var hits: Array = (ctx.state().get("cues") as Array).filter(
		func(cue: String) -> bool: return cue.begins_with("hit:"))
	ctx.expect_eq(hits.size(), 2, "both heroes were hit (%s)" % [hits])

	# The Ranger has marked the boss's row; the boss steps out of it and ends the turn.
	ctx.call_scene(&"debug_windup", [2, "aimed_shot", 4, 1])
	await ctx.wait_frames(2)
	ctx.expect_eq(ctx.state().get("charging"), [2], "the Ranger is charging")
	await ctx.step("ranger charging, lane marked")
	var boss_hp: int = _hp(ctx.state(), 0)
	await _tap_cell(ctx, 4, 2)
	await _tap_cell(ctx, 4, 2)
	await _idle(ctx)
	await _tap_button(ctx, "EndTurnButton")
	await ctx.wait_until(func() -> bool: return _cue_starting(ctx, "banner:Heroes"), "the heroes' banner")
	ctx.expect_eq(ctx.state().get("banner"), "Heroes' turn", "the banner says whose turn it is")
	await ctx.step("heroes' turn banner")
	await ctx.wait_until(func() -> bool: return _cue_starting(ctx, "dodged"), "the dodge")
	await ctx.step("dodged")
	await _idle(ctx)
	var after: Dictionary = ctx.state()
	ctx.expect_eq(_hp(after, 0), boss_hp, "the Aimed Shot missed")
	ctx.expect_eq(after.get("charging"), [], "and the Ranger stopped charging")
	ctx.expect((after.get("cues") as Array).has("banner:Your turn"), "the boss's turn was announced")
	await ctx.step("your turn again")

	# Every hero at 3 health around the boss: one Frost Nova, and the last to fall gets the moment.
	ctx.call_scene(&"debug_place_unit", [1, 3, 2, 3])
	ctx.call_scene(&"debug_place_unit", [2, 5, 2, 3])
	ctx.call_scene(&"debug_place_unit", [3, 4, 3, 3])
	await ctx.wait_frames(2)
	await _tap_button(ctx, "Ability_frost_nova")
	await _tap_button(ctx, "Ability_frost_nova")
	await ctx.wait_until(func() -> bool: return _cue_starting(ctx, "final_blow"), "the final blow")
	await ctx.wait_seconds(0.35)
	await ctx.step("the last hero falls")
	await _idle(ctx)
	ctx.expect_eq(ctx.state().get("winner"), "boss", "the boss won")


func _cue_starting(ctx: ScenarioContext, prefix: String) -> bool:
	for cue: String in ctx.state().get("cues", []):
		if cue.begins_with(prefix):
			return true
	return false


func _hp(state: Dictionary, id: int) -> int:
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == id:
			return int(unit.get("hp"))
	return -1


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
