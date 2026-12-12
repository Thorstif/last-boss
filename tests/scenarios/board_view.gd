extends Scenario
## The boss room as drawn: placeholder tiles, fixed camera, every cell on screen.
## Run at RES=390x844 too: the whole board must still fit a phone in portrait.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


func run(ctx: ScenarioContext) -> void:
	var battle := await ctx.load_scene(BATTLE_SCENE)
	if battle == null:
		return
	var board: Dictionary = ctx.state().get("board", {})
	ctx.expect_eq(board.get("width"), 9, "board is 9 columns wide")
	ctx.expect_eq(board.get("height"), 11, "board is 11 rows tall")

	var visible: Rect2 = battle.get_viewport().get_visible_rect()
	var off_screen: PackedStringArray = []
	for y: int in 11:
		for x: int in 9:
			var pos: Variant = ctx.call_scene(&"debug_cell_to_screen", [x, y])
			if not (pos is Vector2) or not visible.has_point(pos as Vector2):
				off_screen.append("(%d,%d)" % [x, y])
	ctx.expect(off_screen.is_empty(), "every cell is on screen; off screen: %s" % ", ".join(off_screen))
	await ctx.wait_frames(2)
	if ctx.can_screenshot:
		# debug_cell_to_screen must land on the cell it names. The throne is the only gold tile; the
		# boss stands on its middle, so look at its front edge. Every reachable floor tile, doors
		# included, carries the move-range tint over its colour.
		var door_under_tint: Color = Color(0.50, 0.30, 0.16).lerp(Battle.REACH_COLOR, Battle.REACH_COLOR.a)
		_expect_colour_at(ctx, battle, Vector2i(4, 2), BoardView.THRONE_TINT, "throne cell's front edge", 0.4)
		_expect_colour_at(ctx, battle, Vector2i(4, 10), door_under_tint, "door cell (under the range tint)")
	await ctx.step("boss room shown")


## Samples the rendered frame at a cell's screen position and compares hue, ignoring shading.
## `toward_front` moves the sample that far (in cells) toward the cell's edge nearest the camera.
func _expect_colour_at(
		ctx: ScenarioContext, battle: Node, cell: Vector2i, want: Color, what: String,
		toward_front: float = 0.0) -> void:
	var image: Image = battle.get_viewport().get_texture().get_image()
	var visible: Vector2 = battle.get_viewport().get_visible_rect().size
	var screen: Variant = ctx.call_scene(&"debug_cell_to_screen", [cell.x, cell.y])
	if not (screen is Vector2):
		ctx.expect(false, "%s: debug_cell_to_screen returned a Vector2" % what)
		return
	if toward_front > 0.0:
		var front: Variant = ctx.call_scene(&"debug_cell_to_screen", [cell.x, cell.y - 1])
		if front is Vector2:
			screen = (screen as Vector2).lerp(front as Vector2, toward_front)
	var scale: Vector2 = Vector2(image.get_size()) / visible
	var pixel: Color = image.get_pixelv(Vector2i((screen as Vector2) * scale))
	ctx.expect(
		absf(pixel.h - want.h) < 0.05 and pixel.s > 0.3,
		"%s: pixel at %s is hue %.2f, want about %.2f" % [what, screen, pixel.h, want.h]
	)
