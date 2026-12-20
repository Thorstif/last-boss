extends Scenario
## The spell effects themselves, caught mid-flight on the real board: an orb with its halo and
## floor light, a fireball landing, a frost nova, a smite, magic gathering, a prayer. Each is
## fired straight through SpellFx (the spells scenario casts for real, but its screenshots come
## after the effects fade). Every effect must free itself: the board ends with what it started.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	var board := battle.find_child("BoardView", true, false) as BoardView
	if not ctx.expect(board != null, "the battle has a board view"):
		return
	await ctx.wait_frames(2)
	var before: int = board.get_child_count()
	var throne: Vector3 = board.cell_to_world(Vector2i(4, 2)) + Vector3.UP * SpellFx.FLY_HEIGHT
	var far: Vector3 = board.cell_to_world(Vector2i(4, 8)) + Vector3.UP * SpellFx.FLY_HEIGHT

	SpellFx.gather(board, throne, SpellFx.ARCANE, 0.6)
	SpellFx.fly(board, throne, far, SpellFx.ARCANE, 1.2)
	SpellFx.fly(board, board.cell_to_world(Vector2i(2, 4)) + Vector3.UP * 0.6,
		board.cell_to_world(Vector2i(6, 4)) + Vector3.UP * 0.6, SpellFx.ARROW_COLOR, 1.2, 0.0, true)
	await ctx.wait_seconds(0.4)
	await ctx.step("arcane orb in flight over its floor light, an arrow beside it")

	var ground: Vector3 = board.cell_to_world(Vector2i(4, 7))
	SpellFx.burst(board, ground + Vector3.UP * 0.3, SpellFx.FIRE, 40, 3.2)
	SpellFx.ring(board, ground, SpellFx.FIRE, 0.3, 1.6, 0.35)
	SpellFx.floor_light(board, ground, SpellFx.FIRE, 1.9, 0.7)
	SpellFx.linger(board, ground + Vector3.UP * 0.2, SpellFx.EMBER, 16, 1.3, 0.9)
	await ctx.wait_seconds(0.12)
	await ctx.step("fireball landing")
	await ctx.wait_seconds(0.4)
	await ctx.step("embers drifting after it")

	var feet: Vector3 = board.cell_to_world(Vector2i(4, 2))
	SpellFx.ring(board, feet, SpellFx.FROST, 0.3, 1.7, 0.3)
	SpellFx.burst(board, feet + Vector3.UP * 0.3, SpellFx.FROST, 30, 2.6)
	SpellFx.floor_light(board, feet, SpellFx.FROST, 1.8, 0.5)
	SpellFx.linger(board, feet + Vector3.UP * 0.4, SpellFx.FROST, 14, 1.4, -0.15)
	SpellFx.column(board, board.cell_to_world(Vector2i(6, 8)), SpellFx.HOLY, 0.5)
	SpellFx.column(board, board.cell_to_world(Vector2i(2, 8)), SpellFx.HEAL, 0.6, true)
	SpellFx.linger(board, board.cell_to_world(Vector2i(2, 8)) + Vector3.UP * 0.3, SpellFx.HEAL, 12, 0.6, 0.8)
	await ctx.wait_seconds(0.2)
	await ctx.step("frost nova on the throne, smite and prayer below")

	await ctx.wait_until(func() -> bool: return board.get_child_count() <= before, "every effect frees itself", 4.0)
	ctx.expect_eq(board.get_child_count(), before, "the board holds what it did before")
	await ctx.step("all gone")
