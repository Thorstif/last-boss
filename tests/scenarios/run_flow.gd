extends Scenario
## The way into and back into a run: the title screen, a new run that autosaves, a win and an
## upgrade pick, then a "reload" (the scene is loaded again) that offers Continue and lands on the
## same fight with the same upgrade. A save left mid-pick resumes on the pick.

const MAIN_SCENE := "res://scenes/main.tscn"
const SAVE := "user://scenario_run.json"
const SETTINGS := "user://scenario_settings.json"
const RING: Array[Vector2i] = [Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(3, 3)]


func run(ctx: ScenarioContext) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	var main := await ctx.load_scene(MAIN_SCENE)
	if main == null:
		return
	ctx.call_scene(&"debug_set_save_path", [SAVE])
	ctx.call_scene(&"debug_set_settings_path", [SETTINGS])
	await ctx.wait_frames(2)
	var title: Dictionary = ctx.state()
	ctx.expect_eq(title.get("screen"), "title", "the game opens on the title")
	ctx.expect(not title.get("continue"), "with nothing to continue")
	ctx.expect_eq(title.get("start_text"), "Tap to start", "and one big button")
	ctx.expect(title.get("shake") and title.get("vibration"), "screen shake and vibration start on")
	ctx.expect(not title.get("vibration_toggle"), "a desktop cannot vibrate, so it offers no such setting")
	await ctx.step("title")

	await _tap_named(ctx, main, "ShakeToggle")
	ctx.expect(not ctx.state().get("shake"), "a tap turns screen shake off")
	ctx.expect(ctx.state().get("vibration"), "and leaves vibration alone")
	await ctx.step("screen shake off")

	ctx.expect(ctx.state().get("sound") and ctx.state().get("music"), "sound and music start on")
	await _tap_named(ctx, main, "MusicToggle")
	ctx.expect(not ctx.state().get("music"), "a tap turns the music off")
	ctx.expect(ctx.state().get("sound"), "and leaves sound effects on")
	await ctx.step("music off")

	await _tap_named(ctx, main, "StartButton")
	await ctx.wait_frames(3)
	ctx.call_scene(&"debug_battle", [&"debug_set_hero_ai", [false]])
	var fight: Dictionary = ctx.state()
	ctx.expect_eq(fight.get("encounter"), 1, "the tap starts fight 1")
	ctx.expect(not fight.get("feel", {}).get("shake", true), "with screen shake off, as chosen")
	ctx.expect(not fight.get("feel", {}).get("music", true), "and the music off")
	ctx.expect(FileAccess.file_exists(SAVE), "and the run is saved")
	ctx.expect((fight.get("notice") as String).begins_with("Fight 1 of 6"), "the Guild notice names the fight")
	await _settled(ctx)
	ctx.expect_eq(ctx.state().get("waiting_to_enter"), 2, "the party waits outside the door")
	ctx.expect_eq(ctx.state().get("gate_down"), false, "under a raised portcullis")
	await ctx.step("guild notice")
	await _tap_battle_button(ctx, "NoticeButton")
	ctx.expect_eq(ctx.state().get("notice"), "", "Begin closes the notice")
	await ctx.wait_seconds(0.35)
	ctx.expect_eq(ctx.state().get("waiting_to_enter"), 0, "and walks in once the notice is closed")
	ctx.expect_eq(ctx.state().get("gate_down"), false, "the portcullis stays up while they come in")
	await ctx.step("fight 1, heroes filing in")
	await ctx.wait_until(func() -> bool: return ctx.state().get("gate_down"), "the portcullis to slam shut", 3.0)
	await ctx.wait_seconds(0.2)  # it jolts, then the dust goes up along its whole width
	await ctx.step("the portcullis has slammed shut behind them")

	# Win: heroes on 3 health beside the boss, then Frost Nova.
	var slot: int = 0
	for unit: Dictionary in fight.get("units", []):
		if unit.get("team") == 1:
			ctx.call_scene(&"debug_battle", [&"debug_place_unit", [unit.get("id"), RING[slot].x, RING[slot].y, 3]])
			slot += 1
	ctx.call_scene(&"debug_battle", [&"debug_place_unit", [0, 4, 2]])
	await ctx.wait_frames(2)
	await _tap_battle_button(ctx, "Ability_frost_nova")
	await _tap_battle_button(ctx, "Ability_frost_nova")
	await _idle(ctx)
	var won: Dictionary = ctx.state()
	ctx.expect_eq(won.get("winner"), "boss", "fight 1 won")
	var offer: Array = won.get("offer")
	ctx.expect_eq(offer.size(), 3, "an offer is up")
	await ctx.step("won, choosing")

	# Reload mid-pick: Continue comes back to the same offer.
	await _reload(ctx)
	ctx.expect(ctx.state().get("continue"), "the title offers Continue")
	await _tap_named(ctx, ctx.current(), "ContinueButton")
	await ctx.wait_frames(3)
	var picking: Dictionary = ctx.state()
	ctx.expect_eq(picking.get("encounter"), 2, "resumed at fight 2")
	ctx.expect_eq(picking.get("offer"), offer, "with the same offer waiting")
	ctx.expect((picking.get("hint") as String).contains("Choose an upgrade"), "and it asks for the pick")
	await _settled(ctx)
	await ctx.step("resumed on the pick")

	await _tap_battle_button(ctx, "Upgrade_%s" % offer[0])
	await ctx.step("pick selected")
	await _tap_battle_button(ctx, "Upgrade_%s" % offer[0])
	var picked: Dictionary = ctx.state()
	ctx.expect((picked.get("notice") as String).begins_with("Fight 2 of 6"), "the next notice follows the pick")
	await _settled(ctx)
	await ctx.step("notice for fight 2")
	await _tap_battle_button(ctx, "NoticeButton")
	ctx.expect_eq(picked.get("upgrades"), [offer[0]], "the pick is taken")
	ctx.expect_eq(picked.get("input_state"), "IDLE", "and fight 2 is playable")
	if offer[0] == "vitality":  # +15 health on top of what the boss carried out of fight 1
		ctx.expect_eq(picked.get("boss_carry"), int(picking.get("boss_carry")) + 15,
			"and Vitality is in the fight it was picked for")

	await _reload(ctx)
	await _tap_named(ctx, ctx.current(), "ContinueButton")
	await ctx.wait_frames(3)
	var again: Dictionary = ctx.state()
	ctx.expect_eq(again.get("encounter"), 2, "a second reload resumes fight 2")
	ctx.expect((again.get("notice") as String).begins_with("Fight 2 of 6"), "on the Guild notice")
	ctx.expect_eq(again.get("upgrades"), [offer[0]], "with the upgrade kept")
	ctx.expect_eq(again.get("offer"), [], "and no offer")
	ctx.expect_eq(((again.get("log") as Dictionary).get("offers") as Array).size(), 1, "the log kept the pick")
	await _settled(ctx)
	await ctx.step("resumed fight 2")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _reload(ctx: ScenarioContext) -> void:
	await ctx.load_scene(MAIN_SCENE)
	ctx.call_scene(&"debug_set_save_path", [SAVE])
	await ctx.wait_frames(2)


func _idle(ctx: ScenarioContext) -> void:
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the animation to finish")


func _tap_named(ctx: ScenarioContext, root: Node, button_name: String) -> void:
	var button := root.find_child(button_name, true, false) as Button
	if not ctx.expect(button != null and button.is_visible_in_tree(), "%s is showing" % button_name):
		return
	var scale: Vector2 = Vector2(root.get_window().size) / root.get_viewport().get_visible_rect().size
	var rect: Rect2 = button.get_global_rect()
	await ctx.tap((rect.position + rect.size * 0.5) * scale)
	await ctx.wait_frames(2)


func _tap_battle_button(ctx: ScenarioContext, button: String) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_battle", [&"debug_buttons", []])
	if not ctx.expect(buttons.has(button), "%s is on screen" % button):
		return
	var centre: Array = buttons[button]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)


## Fades and dealing cards finish before a screenshot.
func _settled(ctx: ScenarioContext) -> void:
	await ctx.wait_until(func() -> bool: return not ctx.state().get("animating", false), "the screen to settle")
	await ctx.wait_seconds(0.4)
