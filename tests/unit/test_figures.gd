extends GutTest
## The stand-in art: unit figures, the stone pieces of the board and the lair's torches.

const BOARD: BoardDef = preload("res://data/boards/boss_room.tres")


func test_every_unit_kind_gets_its_own_figure() -> void:
	var counts: Dictionary[StringName, int] = {}
	for kind: StringName in [&"knight", &"ranger", &"cleric", &"archmage"]:
		var figure: Figure = autofree(Figure.build(kind, Color.BLUE))
		counts[kind] = figure.part_count()
		assert_gt(figure.part_count(), 6, "%s is more than a block" % kind)
	assert_eq(counts.values().size(), 4)
	var unknown: Figure = autofree(Figure.build(&"stranger", Color.BLUE))
	assert_gt(unknown.part_count(), 0, "an unknown kind still gets a body")


func test_the_boss_stands_taller_and_lifts_its_bar() -> void:
	var boss: UnitView = autofree(UnitView.new())
	boss.setup(0, Color.PURPLE, 60, false, {}, &"archmage")
	var hero: UnitView = autofree(UnitView.new())
	hero.setup(1, Color.BLUE, 30, false, {}, &"knight")
	assert_gt(boss.body.figure().top, hero.body.figure().top)
	assert_gt(boss.bar.position.y, hero.bar.position.y, "the bar clears the wizard's hat")


func test_paint_tints_flashes_and_fades_every_part_but_keeps_the_glow() -> void:
	var figure: Figure = autofree(Figure.build(&"archmage", Color(0.4, 0.2, 0.8)))
	var materials: Array[StandardMaterial3D] = figure.get("_materials")
	figure.paint(Color.CYAN, 0.0, 1.0, 1.0)
	for material: StandardMaterial3D in materials:
		assert_eq(material.albedo_color, Color.WHITE, "a full flash whitens every part")
	figure.set_transparent(true)
	figure.paint(Color.CYAN, 0.0, 0.0, 0.25)
	for material: StandardMaterial3D in materials:
		assert_almost_eq(material.albedo_color.a, 0.25, 0.001, "every part fades together")
	figure.warn(0.5)
	var glowing: Array[bool] = figure.get("_glowing")
	assert_true(glowing.has(true), "the orb glows")
	for index: int in materials.size():
		if glowing[index]:
			assert_ne(materials[index].emission, UnitBody.LOW_COLOR, "the orb keeps its own glow")
		else:
			assert_eq(materials[index].emission, UnitBody.LOW_COLOR, "the rest flickers red")


func test_the_body_rests_back_to_its_own_colours() -> void:
	var body: UnitBody = autofree(UnitBody.new())
	body.setup(Color.BLUE, &"knight")
	var materials: Array[StandardMaterial3D] = body.figure().get("_materials")
	var before: Color = materials[0].albedo_color
	body.flash = 1.0
	body.fade = 0.3
	assert_eq(materials[0].albedo_color, Color(1.0, 1.0, 1.0, 0.3))
	body.rest()
	assert_eq(materials[0].albedo_color, before, "rest undoes the flash and the fade")
	body.set_tint(Color.CYAN, 1.0)
	assert_eq(materials[0].albedo_color, Color.CYAN, "a full tint colours the figure")


func test_torches_hang_on_walls_facing_open_floor() -> void:
	var spots: Array = LairDressing.torch_spots(BOARD)
	assert_eq(spots.size(), 6, "two on the far wall, two on each side")
	for spot: Array in spots:
		var wall: Vector2i = spot[0]
		var front: Vector2i = wall + (spot[1] as Vector2i)
		assert_eq(BOARD.tile_at(wall), BoardDef.Tile.WALL)
		assert_eq(BOARD.tile_at(front), BoardDef.Tile.FLOOR, "nothing in front of the torch at %s" % wall)


func test_stacked_pieces_keep_one_surface_and_colour_each() -> void:
	var low := BoxMesh.new()
	var high := BoxMesh.new()
	var mesh: ArrayMesh = BoardView.stack([[low, Vector3.ZERO, Color.RED], [high, Vector3(0.0, 2.0, 0.0), Color.BLUE]])
	assert_eq(mesh.get_surface_count(), 2)
	assert_eq((mesh.surface_get_material(1) as StandardMaterial3D).albedo_color, Color.BLUE)
	assert_almost_eq(mesh.get_aabb().end.y, 2.5, 0.001, "the second piece is lifted by its offset")
