extends Scenario
## Phase 6 item 7 in play: pick a spell, aim it, see who it would hit, tap again to cast.
## Fireball a cluster, Bolt, Blink, let a turn pass (Burning ticks), then Frost Nova for the win.
## Heroes are staged with debug_place_unit; every cast goes through real buttons and taps.
## Ids: 0 boss (Archmage), 1 Knight (30), 2 Ranger (16), 3 Cleric (14).

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.call_scene(&"debug_start_party", [["knight", "ranger", "cleric"]])
	await ctx.wait_frames(2)
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	for id: String in ["arcane_bolt", "fireball", "frost_nova", "blink"]:
		ctx.expect(buttons.has("Ability_" + id), "there is a button for %s" % id)
	for key: String in buttons:
		var size: Array = buttons[key]["size"]
		ctx.expect(float(size[0]) >= 48.0 and float(size[1]) >= 48.0, "%s is at least 48 px" % key)

	# The Knight and Ranger stand side by side two tiles from the boss; the Cleric hides behind the pillar.
	ctx.call_scene(&"debug_place_unit", [1, 4, 4])
	ctx.call_scene(&"debug_place_unit", [2, 5, 4])
	ctx.call_scene(&"debug_place_unit", [3, 4, 8])
	await ctx.wait_frames(2)
	await ctx.step("staged: boss on the throne, two heroes close, one behind a pillar")

	await _press(ctx, "Ability_fireball")
	ctx.expect_eq(ctx.state().get("input_state"), "TARGETING", "choosing a spell asks for a target")
	await ctx.step("fireball: valid targets lit")
	await _tap_cell(ctx, 4, 4)
	var preview: Dictionary = ctx.state()
	ctx.expect_eq(preview.get("input_state"), "CAST_PREVIEW", "a target tap previews the area")
	ctx.expect_eq(preview.get("cast_target"), [4, 4], "aimed at the Knight's tile")
	var hint: String = preview.get("hint", "")
	ctx.expect(hint.contains("Knight") and hint.contains("Ranger") and not hint.contains("Cleric"),
		"the preview names who is hit: %s" % hint.replace("\n", " | "))
	ctx.expect_eq(preview.get("boss_ap"), 6, "previewing spends nothing")
	await ctx.step("fireball: area and victims previewed")
	await _tap_cell(ctx, 4, 4)
	await _idle(ctx)
	var burnt: Dictionary = ctx.state()
	ctx.expect_eq(_hp(burnt, 1), 25, "the Knight took 5")
	ctx.expect_eq(_hp(burnt, 2), 11, "the Ranger took 5")
	ctx.expect_eq(_hp(burnt, 3), 14, "the Cleric behind the pillar was missed")
	ctx.expect_eq(burnt.get("boss_ap"), 3, "Fireball cost 3 AP")
	ctx.expect_eq((burnt.get("cooldowns") as Dictionary).get("fireball"), 2, "and went on cooldown")
	ctx.expect(_label(burnt, 1).contains("Burn"), "the Knight's label shows Burn: %s" % _label(burnt, 1))
	buttons = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(buttons["Ability_fireball"]["disabled"], "Fireball is greyed out")
	ctx.expect(String(buttons["Ability_fireball"]["text"]).contains("CD 2"), "and says when it is back")
	await ctx.step("fireball cast: damage, Burning, cooldown")

	await _press(ctx, "Ability_arcane_bolt")
	await _tap_cell(ctx, 4, 4)
	await _tap_cell(ctx, 4, 4)
	await _idle(ctx)
	ctx.expect_eq(_hp(ctx.state(), 1), 19, "Bolt did 6 to the Knight")
	ctx.expect_eq(ctx.state().get("boss_ap"), 1, "for 2 AP")

	await _press(ctx, "Ability_blink")
	await _tap_cell(ctx, 2, 2)
	await _tap_cell(ctx, 2, 2)
	await _idle(ctx)
	ctx.expect_eq(_cell(ctx.state(), 0), [2, 2], "Blink moved the boss")
	ctx.expect_eq(ctx.state().get("boss_ap"), 0, "for 1 AP")
	buttons = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(buttons["Ability_arcane_bolt"]["disabled"], "with no AP left the other spells are unavailable")
	await ctx.step("out of AP after Bolt and Blink")

	await _press(ctx, "Ability_fireball")
	ctx.expect_eq(ctx.state().get("input_state"), "IDLE", "a disabled spell cannot be picked")

	await _tap_button(ctx, "EndTurnButton")
	await _idle(ctx)
	var next: Dictionary = ctx.state()
	ctx.expect_eq(next.get("round"), 2, "round 2")
	ctx.expect_eq(_hp(next, 1), 17, "the Knight burned for 2 on its turn")
	ctx.expect_eq(_hp(next, 2), 9, "so did the Ranger")
	ctx.expect_eq(next.get("boss_ap"), 6, "no AP was banked, so a plain 6")
	await ctx.step("round 2: Burning has ticked")

	# Close the party in on the boss at 3 health each: one Frost Nova should finish all three.
	ctx.call_scene(&"debug_place_unit", [1, 3, 1, 3])
	ctx.call_scene(&"debug_place_unit", [2, 3, 2, 3])
	ctx.call_scene(&"debug_place_unit", [3, 3, 3, 3])
	await _press(ctx, "Ability_frost_nova")
	var nova: Dictionary = ctx.state()
	ctx.expect_eq(nova.get("input_state"), "CAST_PREVIEW", "a self spell previews at once")
	ctx.expect((nova.get("hint") as String).contains("Hits"), "and says who it hits")
	await ctx.step("nova previewed over three adjacent heroes")
	await _press(ctx, "Ability_frost_nova")
	await _idle(ctx)
	var done: Dictionary = ctx.state()
	ctx.expect_eq(done.get("winner"), "boss", "every hero is dead: the boss wins")
	ctx.expect_eq(_hp(done, 1) + _hp(done, 2) + _hp(done, 3), 0, "nobody is left standing")
	ctx.expect((done.get("hint") as String).contains("Victory"), "the HUD says so")
	buttons = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(buttons["EndTurnButton"]["disabled"], "the way on waits for an upgrade to be chosen")
	var offer: Array = done.get("offer")
	ctx.expect_eq(offer.size(), 3, "three upgrades are offered")
	await _tap_button(ctx, "Upgrade_%s" % offer[0])
	buttons = ctx.call_scene(&"debug_buttons", [])
	ctx.expect(not buttons["EndTurnButton"]["disabled"], "once chosen, the End turn button is the way on")
	ctx.expect_eq(buttons["EndTurnButton"]["text"], "Next fight", "and says so")
	await ctx.step("victory")


func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish")


func _press(ctx: ScenarioContext, button: String) -> void:
	await _tap_button(ctx, button)


func _tap_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)
	if button == "EndTurnButton" and ctx.state().get("confirm_end", false):
		await ctx.tap(Vector2(centre[0], centre[1]))  # confirm losing the spare AP
		await ctx.wait_frames(2)


func _tap_cell(ctx: ScenarioContext, x: int, y: int) -> void:
	var pos: Vector2 = ctx.call_scene(&"debug_cell_to_window", [x, y])
	await ctx.tap(pos)
	await ctx.wait_frames(2)


func _unit(state: Dictionary, id: int) -> Dictionary:
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == id:
			return unit
	return {}


func _hp(state: Dictionary, id: int) -> int:
	return _unit(state, id).get("hp", -1)


func _cell(state: Dictionary, id: int) -> Array:
	return _unit(state, id).get("cell", [])


func _label(state: Dictionary, id: int) -> String:
	return _unit(state, id).get("label", "")
