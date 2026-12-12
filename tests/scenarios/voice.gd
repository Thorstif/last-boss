extends Scenario
## The game's voice: named heroes with a line about them on their card, last words as a hero
## falls alone, the Archmage's remark on a double kill and on the result, the tavern's account
## on a lost run's card, and the heroes who beat the boss back by name in the next run.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.call_scene(&"debug_forget_legends", [])
	ctx.call_scene(&"debug_start_party", [["knight", "ranger", "cleric"]])
	await ctx.wait_frames(2)
	await _idle(ctx)
	ctx.call_scene(&"debug_place_unit", [0, 4, 1])
	ctx.call_scene(&"debug_place_unit", [1, 4, 3, 1])
	ctx.call_scene(&"debug_place_unit", [2, 7, 1])
	ctx.call_scene(&"debug_place_unit", [3, 1, 5])
	await ctx.wait_frames(2)
	var knight: String = _name_of(ctx, 1)
	ctx.expect(knight != "" and _name_of(ctx, 2) != "" and _name_of(ctx, 3) != "", "every hero has a name")

	# The Knight's card: its name and who it is.
	await _tap_cell(ctx, 4, 3)
	var info: String = ctx.state().get("hint", "")
	ctx.expect(info.contains("\n%s the Knight" % knight), "the card names the Knight (%s)" % info)
	ctx.expect(info.contains(" %s " % knight), "and says who they are")
	await ctx.step("hero card")
	await _tap_cell(ctx, 4, 3)

	# An Arcane Bolt finishes the Knight alone: last words.
	await _tap_button(ctx, "Ability_arcane_bolt")
	await _tap_cell(ctx, 4, 3)
	await _tap_cell(ctx, 4, 3)
	await ctx.wait_until(func() -> bool: return _has_cue(ctx, "last_words"), "last words")
	await ctx.wait_seconds(0.3)
	ctx.expect((ctx.state().get("subtitle") as String).begins_with("%s the Knight:" % knight), "the Knight speaks")
	await ctx.step("last words")
	await _idle(ctx)

	# Ranger and Cleric at 1 health beside the boss: a double kill, and a remark on it.
	ctx.call_scene(&"debug_place_unit", [2, 3, 1, 1])
	ctx.call_scene(&"debug_place_unit", [3, 5, 1, 1])
	await ctx.wait_frames(2)
	await _tap_button(ctx, "Ability_frost_nova")
	await _tap_button(ctx, "Ability_frost_nova")
	await ctx.wait_until(func() -> bool: return _has_cue(ctx, "bark:multi_kill"), "the Archmage's remark")
	await ctx.wait_seconds(0.3)
	ctx.expect((ctx.state().get("subtitle") as String).begins_with("The Evil Archmage:"), "the Archmage remarks")
	await ctx.step("double kill remark")
	await ctx.wait_until(func() -> bool: return ctx.state().get("picking", false), "the upgrade pick")
	await ctx.wait_seconds(0.6)
	await ctx.step("victory quip on the pick")
	var card: String = "Upgrade_%s" % ctx.state().get("offer")[0]
	await _tap_button(ctx, card)
	await _tap_button(ctx, card)
	await _idle(ctx)

	# Fight 2: the boss on 1 health with a hero beside it, and the heroes win.
	ctx.call_scene(&"debug_set_hero_ai", [true])
	var heroes: Array = _heroes(ctx)
	ctx.call_scene(&"debug_place_unit", [0, 4, 2, 1])
	ctx.call_scene(&"debug_place_unit", [heroes[0]["id"], 4, 3])
	await _tap_button(ctx, "EndTurnButton")
	await _tap_button(ctx, "EndTurnButton")
	await ctx.wait_until(func() -> bool: return ctx.state().get("summary", "") != "", "the summary", 10.0)
	await ctx.wait_seconds(0.6)
	var summary: String = ctx.state().get("summary", "")
	ctx.expect(summary.contains("carried the news"), "the tavern says who beat the boss")
	ctx.expect(summary.contains("Among the fallen: "), "and remembers one of the fallen")
	ctx.expect(summary.contains("“"), "the Archmage has a last word")
	await ctx.step("tavern account")

	# A new run: whoever beat the boss is back, by name.
	var legends: Array = []
	for hero: Dictionary in _heroes(ctx):
		if hero["hp"] > 0:
			legends.append(hero["hero_name"])
	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)
	var back: Array = (ctx.state().get("legends", []) as Array).map(func(l: Dictionary) -> String: return l["name"])
	ctx.expect_eq(back, legends, "the survivors are the next run's legends")
	var met: String = ""
	for hero: Dictionary in _heroes(ctx):
		if legends.has(hero["hero_name"]):
			met = hero["hero_name"]
			await _tap_cell(ctx, hero["cell"][0], hero["cell"][1])
	if met != "":
		ctx.expect((ctx.state().get("hint") as String).contains("killed you in fight 2"), "a legend's card says so")
		await ctx.step("a legend returns")


func _name_of(ctx: ScenarioContext, id: int) -> String:
	for unit: Dictionary in ctx.state().get("units", []):
		if unit["id"] == id:
			return unit["hero_name"]
	return ""


func _heroes(ctx: ScenarioContext) -> Array:
	return (ctx.state().get("units", []) as Array).filter(func(u: Dictionary) -> bool: return u["team"] == Team.HERO)


func _has_cue(ctx: ScenarioContext, cue: String) -> bool:
	return (ctx.state().get("cues", []) as Array).has(cue)


func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish", 10.0)


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	if not buttons.has(button):
		ctx.expect(false, "button %s is on screen (%s)" % [button, buttons.keys()])
		return
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	await ctx.tap(ctx.call_scene(&"debug_cell_to_window", [x, y]))
	await ctx.wait_frames(2)
