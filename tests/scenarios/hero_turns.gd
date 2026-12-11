extends Scenario
## Phase 6 item 8 in play: the boss does nothing for three rounds and the party plays itself.
## Heroes should close on the boss and hurt it, and no two units may ever share a tile.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	ctx.call_scene(&"debug_start_party", [["knight", "ranger", "cleric"]])
	await ctx.wait_frames(2)
	var start: Dictionary = ctx.state()
	var start_distance: int = _closest_hero(start)
	await ctx.step("round 1: the Ranger has already acted")

	var last_hp: int = _boss_hp(start)
	for round_number: int in [2, 3, 4]:
		await _end_turn(ctx)
		var now: Dictionary = ctx.state()
		ctx.expect_eq(now.get("round"), round_number, "round %d begins" % round_number)
		ctx.expect_eq(now.get("turn_owner"), "boss", "back to the boss")
		ctx.expect(_boss_hp(now) <= last_hp, "the boss never heals itself")
		last_hp = _boss_hp(now)
		ctx.expect(_no_overlaps(now), "no two units share a tile in round %d" % round_number)
		await ctx.step("round %d: the party has acted" % round_number)

	var end: Dictionary = ctx.state()
	ctx.expect(_boss_hp(end) < 60, "the party hurt the boss (now %d/60)" % _boss_hp(end))
	ctx.expect(_closest_hero(end) < start_distance, "the party closed in: %d -> %d" % [start_distance, _closest_hero(end)])


func _end_turn(ctx: ScenarioContext) -> void:
	var buttons: Dictionary = ctx.call_scene(&"debug_buttons", [])
	var centre: Array = buttons["EndTurnButton"]["center"]
	await ctx.tap(Vector2(centre[0], centre[1]))
	await ctx.wait_frames(2)
	if ctx.state().get("confirm_end", false):
		await ctx.tap(Vector2(centre[0], centre[1]))  # confirm losing the spare AP
		await ctx.wait_frames(2)
	await ctx.wait_until(
		func() -> bool: return ctx.state().get("input_state") in ["IDLE", "LOCKED"] \
			and not ctx.state().get("animating", true), "the heroes to finish their turns")


func _boss_hp(state: Dictionary) -> int:
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == 0:
			return unit.get("hp")
	return -1


func _closest_hero(state: Dictionary) -> int:
	var boss: Array = []
	for unit: Dictionary in state.get("units", []):
		if unit.get("id") == 0:
			boss = unit.get("cell")
	var best: int = 99
	for unit: Dictionary in state.get("units", []):
		if unit.get("team") == 1 and unit.get("hp") > 0:
			var cell: Array = unit.get("cell")
			best = mini(best, maxi(absi(cell[0] - boss[0]), absi(cell[1] - boss[1])))
	return best


func _no_overlaps(state: Dictionary) -> bool:
	var seen: Dictionary = {}
	for unit: Dictionary in state.get("units", []):
		if unit.get("hp") > 0:
			var key: String = str(unit.get("cell"))
			if seen.has(key):
				return false
			seen[key] = true
	return true
