extends Scenario
## The battle's information on demand: the turn-order strip, tapping a hero for its card and
## threat range, long-pressing a spell for its tooltip, End turn asking before AP is thrown away,
## a once-only hint, the Resolve counter, status icons and undoing a move.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_reset_hints", [])
	ctx.call_scene(&"debug_set_hero_ai", [false])
	ctx.call_scene(&"debug_start_party", [["knight", "ranger"]])
	await ctx.wait_frames(2)
	await _idle(ctx)
	ctx.call_scene(&"debug_place_unit", [0, 4, 2])
	ctx.call_scene(&"debug_place_unit", [1, 3, 6])
	ctx.call_scene(&"debug_place_unit", [2, 4, 6])
	await ctx.wait_frames(2)
	var start: Dictionary = ctx.state()
	var strip: Array = start.get("turn_strip")
	ctx.expect_eq(strip.size(), 3, "the strip shows all three units (%s)" % [strip])
	ctx.expect_eq(strip[0] if not strip.is_empty() else "", "You", "starting with the boss, who acts now")
	await ctx.step("turn strip")

	await _tap_cell(ctx, 3, 6)
	var card: Dictionary = ctx.state()
	ctx.expect_eq(card.get("inspected"), 1, "tapping the Knight inspects it")
	ctx.expect((card.get("hint") as String).contains("Knight 30/30"), "its card shows its health")
	ctx.expect(int(card.get("threat")) > 10, "and its threat range is drawn (%d tiles)" % card.get("threat"))
	ctx.expect_eq(card.get("input_state"), "IDLE", "nothing was armed or moved")
	ctx.expect_eq(card.get("glowing"), [1], "the Knight glows")
	ctx.expect_eq(card.get("strip_selected"), 1, "and its turn-strip chip is marked as selected")
	ctx.expect_eq(card.get("strip_acting"), 0, "while the boss's chip still shows who acts")
	await ctx.step("hero info card")

	await _tap_button(ctx, "Turn_2")
	var chip: Dictionary = ctx.state()
	ctx.expect_eq(chip.get("inspected"), 2, "tapping the Ranger's chip inspects the Ranger")
	ctx.expect_eq(chip.get("glowing"), [2], "the Ranger glows instead of the Knight")
	ctx.expect_eq(chip.get("strip_selected"), 2, "and its chip is the selected one")
	ctx.expect((chip.get("hint") as String).contains("Ranger"), "its card shows")
	await ctx.step("chip tapped")

	await _tap_cell(ctx, 6, 3)  # a pillar: nothing to do there but close the card
	var closed: Dictionary = ctx.state()
	ctx.expect_eq(closed.get("inspected"), -1, "tapping elsewhere closes the card")
	ctx.expect_eq(closed.get("glowing"), [], "the glow goes")
	ctx.expect_eq(closed.get("strip_selected"), -1, "and so does the chip's mark")
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons["Ability_fireball"]["center"]
	await ctx.long_press(Vector2(centre[0], centre[1]), 0.8)
	await ctx.wait_frames(3)
	var tip: Dictionary = ctx.state()
	ctx.expect((tip.get("hint") as String).contains("\nFireball: 3 AP, cooldown 2"), "a long-press shows the tooltip")
	ctx.expect_eq(tip.get("selected_ability"), "", "and does not arm the spell")
	await ctx.step("ability tooltip")

	await _tap_button(ctx, "EndTurnButton")
	var asking: Dictionary = ctx.state()
	ctx.expect(asking.get("confirm_end"), "End turn with 6 AP asks first")
	ctx.expect_eq(asking.get("turn_owner"), "boss", "and the turn has not ended")
	var labels: Dictionary = ctx.call_scene(&"debug_buttons", [])
	ctx.expect_eq(labels["EndTurnButton"]["text"], "Lose 4 AP?", "the button says what would be lost")
	await ctx.step("end turn asks")

	await _tap_button(ctx, "EndTurnButton")
	await ctx.wait_until(func() -> bool: return int(ctx.state().get("strip_acting")) > 0, "a hero's turn on the strip")
	var hero_turn: Dictionary = ctx.state()
	ctx.expect(int(hero_turn.get("strip_acting")) in [1, 2], "the strip shows a hero acting while its turn plays")
	ctx.expect_eq((hero_turn.get("turn_strip") as Array)[0], "K" if hero_turn.get("strip_acting") == 1 else "R",
		"and starts from that hero")
	await ctx.step("hero acting on the strip")
	await _idle(ctx)
	var next: Dictionary = ctx.state()
	ctx.expect_eq(next.get("strip_acting"), 0, "back to the boss on the strip")
	ctx.expect_eq(next.get("turn_owner"), "boss", "the second tap ended it; back to the boss")
	ctx.expect((next.get("hint") as String).contains("carry into your next turn"), "with a once-only AP hint")
	await ctx.step("once-only hint")

	ctx.call_scene(&"debug_set_round", [5])
	await ctx.wait_frames(2)
	ctx.expect((ctx.state().get("hint") as String).contains("Resolve in 2"), "round 5 warns of Resolve")
	ctx.call_scene(&"debug_set_round", [8])
	await ctx.wait_frames(2)
	var resolve: String = ctx.state().get("hint")
	ctx.expect(resolve.contains("Resolve +2"), "round 8 shows Resolve +2 (%s)" % [resolve])
	await ctx.step("resolve counter")

	# Status icons: a Knight that is burning and rooted shows two icons under its health bar.
	ctx.call_scene(&"debug_add_status", [1, "burning", 2])
	ctx.call_scene(&"debug_add_status", [1, "rooted", 1])
	await ctx.wait_frames(2)
	var marked: Dictionary = ctx.state()
	ctx.expect((marked.get("units") as Array)[1]["label"].contains("Burn"), "traces still name the statuses")
	await ctx.step("status icons")

	# Undo: walk two tiles, then take it back with the Cancel button, which now says Undo.
	var before: Array = (ctx.state().get("units") as Array)[0]["cell"]
	var ap_before: int = ctx.state().get("boss_ap")
	await _tap_cell(ctx, 4, 4)
	await _tap_cell(ctx, 4, 4)
	await _idle(ctx)
	var moved: Dictionary = ctx.state()
	ctx.expect_eq((moved.get("units") as Array)[0]["cell"], [4, 4], "the boss walked")
	ctx.expect_eq(moved.get("undo"), 1, "and the move can be undone")
	var undo_buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	ctx.expect_eq(undo_buttons["CancelButton"]["text"], "Undo move", "Cancel offers Undo")
	await ctx.step("moved, undo offered")
	await _tap_button(ctx, "CancelButton")
	var undone: Dictionary = ctx.state()
	ctx.expect_eq((undone.get("units") as Array)[0]["cell"], before, "Undo puts the boss back")
	ctx.expect_eq(undone.get("boss_ap"), ap_before, "with its AP")
	ctx.expect_eq(undone.get("undo"), 0, "and nothing left to undo")
	await ctx.step("move undone")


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
