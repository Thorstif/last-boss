extends Scenario
## The sound board: the title's Sound test opens it, every sound has a button big enough to tap
## and a line on when it plays, a tap plays it, the music's moods can be heard one by one, and
## Back returns to the title.

const MAIN_SCENE := "res://scenes/main.tscn"
const SETTINGS := "user://scenario_settings.json"


func run(ctx: ScenarioContext) -> void:
	var main := await ctx.load_scene(MAIN_SCENE)
	if main == null:
		return
	ctx.call_scene(&"debug_set_settings_path", [SETTINGS])
	await ctx.wait_frames(2)
	await _tap_named(ctx, main, "SoundTestButton")
	var board: Dictionary = ctx.state()
	ctx.expect_eq(board.get("screen"), "sound_board", "Sound test opens the sound board")
	ctx.expect(int(board.get("sounds", 0)) > 40, "with every sound (%s)" % board.get("sounds"))
	var small: Array[String] = []
	var buttons: int = 0
	var undescribed: Array[String] = []
	for node: Node in main.find_children("Sound_*", "Button", true, false):
		buttons += 1
		if (node as Button).size.y < 48.0 or (node as Button).size.x < 48.0:
			small.append(node.name)
		var when := node.get_parent().get_node_or_null(^"When") as Label
		if when == null or when.text.length() < 10 or not when.is_visible_in_tree():
			undescribed.append(node.name)
	ctx.expect_eq(buttons, int(board.get("sounds", 0)), "a button for each")
	ctx.expect(small.is_empty(), "each at least 48 px (too small: %s)" % [small])
	ctx.expect(undescribed.is_empty(), "each says when it plays (missing: %s)" % [undescribed])
	await ctx.step("sound board")

	var list_top: float = _top_of(main, "Music_calm")
	await _tap_named(ctx, main, "Sound_click")
	ctx.expect_eq(ctx.state().get("last_played"), "click", "a tap plays its sound")
	await _tap_named(ctx, main, "Music_danger")  # the longest line at the top
	ctx.expect_eq(_top_of(main, "Music_calm"), list_top, "a long line at the top does not move the list")
	var music_before: bool = ctx.state().get("music")  # earlier scenarios in the same run may leave it playing
	await _tap_named(ctx, main, "MusicButton")
	ctx.expect_eq(ctx.state().get("music"), not music_before, "the music button starts or stops the theme")
	await _tap_named(ctx, main, "MusicButton")
	ctx.expect_eq(ctx.state().get("music"), music_before, "and a second tap undoes it")
	await _tap_named(ctx, main, "Music_heroes")
	ctx.expect(ctx.state().get("music"), "a mood starts the music")
	ctx.expect_eq(ctx.state().get("mood"), "heroes", "in that mood")
	await _tap_named(ctx, main, "Music_danger")
	ctx.expect_eq(ctx.state().get("mood"), "danger", "and the wind-up layer can be heard too")
	await ctx.step("played a sound")

	await _tap_named(ctx, main, "BackButton")
	ctx.expect_eq(ctx.state().get("screen"), "title", "Back returns to the title")
	await ctx.step("back on the title")


func _top_of(root: Node, node_name: String) -> float:
	var control := root.find_child(node_name, true, false) as Control
	return control.get_global_rect().position.y if control != null else -1.0


func _tap_named(ctx: ScenarioContext, root: Node, node_name: String) -> void:
	var control := root.find_child(node_name, true, false) as Control
	if not ctx.expect(control != null and control.is_visible_in_tree(), "%s is showing" % node_name):
		return
	var scale: Vector2 = Vector2(root.get_window().size) / root.get_viewport().get_visible_rect().size
	var rect: Rect2 = control.get_global_rect()
	await ctx.tap((rect.position + rect.size * 0.5) * scale)
	await ctx.wait_frames(2)
