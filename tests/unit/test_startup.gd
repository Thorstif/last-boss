extends GutTest
## Startup: the title comes first, the battle is built (and drawn once) behind it, and the tap
## on the title only starts the run.

const MAIN := preload("res://scenes/main.tscn")
const BATTLE := preload("res://scenes/battle/battle.tscn")
const SAVE := "user://test_startup_run.json"
const SETTINGS := "user://test_startup_settings.json"


func after_each() -> void:
	for path: String in [SAVE, SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _built_battle() -> Battle:
	var battle := BATTLE.instantiate() as Battle
	battle.start_on_ready = false
	battle.hints_path = SETTINGS
	add_child_autofree(battle)
	return battle


func test_a_battle_built_to_wait_has_its_room_and_warm_up_but_no_run() -> void:
	var battle: Battle = _built_battle()
	await wait_frames(2)
	assert_null(battle.get("_state"), "no fight yet")
	assert_false((battle.get_node("Hud") as CanvasLayer).visible, "its HUD stays off the title")
	var board: BoardView = battle.get_node("%BoardView")
	var warmup: Node = board.get_node_or_null("Warmup")
	assert_not_null(warmup, "the warm-up figures are on the board")
	var views: Array = warmup.get_children().filter(func(child: Node) -> bool: return child is UnitView)
	assert_eq(views.size(), 8, "the boss and each hero the run can bring (knight, ranger, cleric), twice")
	var fading: int = views.filter(func(view: UnitView) -> bool:
		return view.body.figure().materials()[0].transparency != BaseMaterial3D.TRANSPARENCY_DISABLED).size()
	assert_eq(fading, 4, "once solid and once fading, as in a death")
	for pattern: int in BoardView.Pattern.values():
		assert_eq(board.layer_cells(StringName(BattleWarmup.LAYER_PREFIX + str(pattern))).size(), 1,
			"a highlight in pattern %d" % pattern)
	var first: UnitView = views[0]
	assert_true(first.shown_effects().size() >= StatusFx.SHOWN.size(), "statuses on show: %s" % [first.shown_effects()])
	assert_true(views[1].body.charging() and views[1].body.selected, "the wind-up and selection rings")
	for kind: String in ["Tether", "Trophies", "CPUParticles3D"]:
		assert_gt(warmup.find_children("*", kind, true, false).size(), 0, "a %s" % kind)
	assert_eq(board.occluders().faded().size(), board.occluders().count(), "every pillar drawn see-through")
	var grade: ScreenGrade = battle.get("_grade")
	assert_eq(grade.layer, -1, "the screen grade is drawn under the title")
	await wait_seconds(BattleWarmup.GRADE_SECONDS + 0.1)
	assert_eq(grade.layer, 0, "for a moment only")
	assert_eq(board.occluders().faded(), [] as Array[Vector2i], "and the pillars solid again")


func test_a_tap_on_a_waiting_battle_does_nothing() -> void:
	var battle: Battle = _built_battle()
	await wait_frames(2)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = false
	tap.position = Vector2(360, 640)
	battle.call(&"_unhandled_input", tap)
	assert_null(battle.get("_state"), "still waiting, and no error")


func test_start_clears_the_warm_up_and_begins_the_run() -> void:
	var battle: Battle = _built_battle()
	await wait_frames(2)
	battle.start()
	await wait_frames(2)
	var board: BoardView = battle.get_node("%BoardView")
	assert_null(board.get_node_or_null("Warmup"), "the warm-up figures are gone")
	assert_eq(board.layer_cells(StringName(BattleWarmup.LAYER_PREFIX + "0")).size(), 0, "and their highlights")
	assert_true((battle.get_node("Hud") as CanvasLayer).visible)
	assert_eq(battle.debug_state().get("turn_owner"), "boss", "the fight is on")


func _battles(main: Node) -> Array:
	return main.get_children().filter(func(child: Node) -> bool: return child is Battle)


func _main() -> Node:
	var main: Node = MAIN.instantiate()
	main.set(&"save_path", SAVE)
	main.set(&"settings_path", SETTINGS)
	add_child_autofree(main)
	return main


func test_the_battle_is_built_behind_the_title_and_the_tap_starts_that_one() -> void:
	var main: Node = _main()
	await wait_until(func() -> bool: return main.call(&"battle_ready"), 5.0)
	assert_true(main.call(&"battle_ready"), "built while the title shows")
	assert_eq(main.call(&"debug_state").get("screen"), "title", "and the title is still up")
	var built: Battle = _battles(main)[0]
	await wait_frames(Main.WARM_FRAMES + 2)
	assert_false(built.visible, "hidden once drawn")
	main.call(&"_start", false)
	assert_true(built.visible)
	assert_eq(main.get(&"_battle"), built, "the tap starts the battle already built")
	assert_eq(main.call(&"debug_state").get("turn_owner"), "boss")


func test_a_tap_before_the_battle_is_built_builds_it_then() -> void:
	var main: Node = _main()
	main.call(&"_start", false)
	assert_not_null(main.get(&"_battle"))
	assert_eq(main.call(&"debug_state").get("turn_owner"), "boss")
	await wait_frames(Main.WARM_FRAMES + 3)
	assert_eq(_battles(main).size(), 1, "and builds no second one")
	assert_true((main.get(&"_battle") as Node3D).visible, "nor hides it")
