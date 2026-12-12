extends Scenario
## Force Wave throws a hero into the side wall: the preview says so, and the hero slams into the
## wall (a jolt, dust and "Slam!") and takes the blocked-push damage. Then a hero falls, and the
## dust rises where its body lands.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.call_scene(&"debug_start_party", [["knight", "ranger"]])
	await ctx.wait_frames(2)
	await _idle(ctx)
	# The Knight one tile off the side wall, level with the boss: a push of 2 has room for 1.
	ctx.call_scene(&"debug_place_unit", [0, 4, 4])
	ctx.call_scene(&"debug_place_unit", [1, 6, 4])
	ctx.call_scene(&"debug_place_unit", [2, 2, 8])
	await ctx.wait_frames(2)
	var knight_hp: int = _unit(ctx.state(), 1).get("hp")

	await _tap_button(ctx, "Ability_force_wave")
	await _tap_cell(ctx, 6, 4)
	var hint: String = ctx.state().get("hint")
	ctx.expect(hint.contains("Knight -3 (slammed into the wall)"), "the preview warns of the slam: %s" % hint)
	await ctx.step("force wave previewed into the wall")

	await _tap_cell(ctx, 6, 4)
	await ctx.wait_until(func() -> bool: return (ctx.state().get("cues", []) as Array).has("slam"), "the slam")
	await ctx.step("the knight slams into the wall")
	await ctx.wait_seconds(0.2)
	await ctx.step("the damage number follows above it")
	await ctx.wait_seconds(0.3)
	await ctx.step("slam and damage number drift apart")

	await _idle(ctx)
	var knight: Dictionary = _unit(ctx.state(), 1)
	ctx.expect_eq(knight.get("cell"), [7, 4], "pushed one tile, up against the wall")
	ctx.expect_eq(knight.get("hp"), knight_hp - 3, "and hurt by the slam")
	await ctx.step("after the slam")

	# A hero falls: the dust goes up where its body lands, not where it stood.
	ctx.call_scene(&"debug_place_unit", [2, 4, 2, 1])
	await ctx.wait_frames(2)
	await _tap_button(ctx, "Ability_arcane_bolt")
	await _tap_cell(ctx, 4, 2)
	await _tap_cell(ctx, 4, 2)
	await ctx.wait_until(func() -> bool: return (ctx.state().get("cues", []) as Array).has("death"), "the ranger to fall")
	await ctx.wait_seconds(0.25)
	await ctx.step("the ranger falls")
	await ctx.wait_seconds(0.15)
	await ctx.step("dust rises where it landed")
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


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	await ctx.tap(ctx.call_scene(&"debug_cell_to_window", [x, y]))
	await ctx.wait_frames(2)


func _unit(state: Dictionary, id: int) -> Dictionary:
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == id:
			return unit
	return {}
