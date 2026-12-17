extends Scenario
## A pillar, or the low wall at the throne end, fades to see-through while a unit stands behind
## it, and comes back once nobody does.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.expect_eq(ctx.state().get("faded"), [], "nothing hidden, nothing faded")
	await ctx.step("all solid")

	# Up the screen is further from the camera: (4, 6) is behind the middle pillar at (4, 5).
	ctx.call_scene(&"debug_place_unit", [1, 4, 6])
	ctx.call_scene(&"debug_place_unit", [2, 6, 4])  # behind the pillar at (6, 3)
	ctx.call_scene(&"debug_place_unit", [0, 3, 1])  # the boss just past the low wall
	await ctx.wait_seconds(0.4)
	var faded: Array = ctx.state().get("faded")
	ctx.expect(faded.has([4, 5]), "the middle pillar fades for the knight behind it (%s)" % [faded])
	ctx.expect(faded.has([6, 3]), "the right pillar fades for the ranger behind it")
	for solid: Array in [[2, 3], [2, 7], [6, 7]]:
		ctx.expect(not faded.has(solid), "the pillar at %s, with nobody behind it, stays solid" % [solid])
	await ctx.step("units behind pillars")

	ctx.call_scene(&"debug_place_unit", [1, 4, 4])  # in front of the middle pillar now
	ctx.call_scene(&"debug_place_unit", [2, 5, 6])
	ctx.call_scene(&"debug_place_unit", [0, 4, 2])
	await ctx.wait_seconds(0.4)
	faded = ctx.state().get("faded")
	ctx.expect(not faded.has([4, 5]) and not faded.has([6, 3]), "they come back once nobody is behind (%s)" % [faded])
	await ctx.step("in front again")
