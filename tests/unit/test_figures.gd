extends GutTest
## The art: KayKit unit figures (repainted per team), the board's dungeon pieces and the torches.

const BOARD: BoardDef = preload("res://data/boards/boss_room.tres")


func test_every_unit_kind_gets_its_model_and_gear() -> void:
	for kind: StringName in [&"knight", &"ranger", &"cleric", &"archmage"]:
		var figure: Figure = autofree(Figure.build(kind, Color.BLUE))
		assert_gt(figure.part_count(), 6, "%s is a whole character" % kind)
		assert_eq(figure.find_children("*", "BoneAttachment3D", true, false).size() > 0, true,
			"%s holds its gear" % kind)
	var unknown: Figure = autofree(Figure.build(&"stranger", Color.BLUE))
	assert_gt(unknown.part_count(), 0, "an unknown kind still gets a body")


func test_the_cleric_is_the_mage_without_its_hat() -> void:
	var cleric: Figure = autofree(Figure.build(&"cleric", Color.GOLD))
	for node: Node in cleric.find_children("Mage_Hat", "MeshInstance3D", true, false):
		assert_false((node as MeshInstance3D).visible)


func test_repaint_changes_only_the_listed_cells_and_keeps_their_shading() -> void:
	var image := Image.create_empty(16, 8, false, Image.FORMAT_RGBA8)  # cells of 2 x 2
	image.fill(Color(0.5, 0.2, 0.2))
	image.set_pixel(0, 2, Color(0.8, 0.8, 0.8))  # cell (0, 1): bright pixel...
	image.set_pixel(0, 3, Color(0.4, 0.4, 0.4))  # ...and one half as bright
	var atlas: Texture2D = ImageTexture.create_from_image(image)
	var painted: Image = Figure.repaint(atlas, {Vector2i(0, 1): Figure.TEAM}, Color(0.2, 0.4, 1.0)).get_image()
	assert_almost_eq(painted.get_pixel(0, 2).h, Color(0.2, 0.4, 1.0).h, 0.02, "the cell takes the team's hue")
	assert_almost_eq(painted.get_pixel(0, 3).v, painted.get_pixel(0, 2).v * 0.5, 0.02, "and keeps its shading")
	assert_eq(painted.get_pixel(4, 2), image.get_pixel(4, 2), "other cells stay as they were")


func test_repaint_reaches_the_smaller_mipmaps_seen_from_afar() -> void:
	var image := Image.create_empty(16, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.8, 0.1, 0.1))
	image.generate_mipmaps()  # like KayKit's imported atlases
	var painted: Image = Figure.repaint(ImageTexture.create_from_image(image),
		{Vector2i(0, 0): Color.BLUE, Vector2i(1, 0): Color.BLUE}, Color.WHITE).get_image()
	assert_true(painted.has_mipmaps())
	var level: PackedByteArray = painted.get_data().slice(painted.get_mipmap_offset(1))
	assert_gt(level[2], level[0], "the half-size copy of a repainted cell is blue too, not the old red")


func test_figures_of_one_class_differ_by_team_colour() -> void:
	var blue: Figure = autofree(Figure.build(&"knight", Color.BLUE))
	var red: Figure = autofree(Figure.build(&"knight", Color.RED))
	assert_ne(blue.materials()[0].albedo_texture, red.materials()[0].albedo_texture)
	var other_blue: Figure = autofree(Figure.build(&"knight", Color.BLUE))
	assert_eq(blue.materials()[0].albedo_texture, other_blue.materials()[0].albedo_texture, "one atlas per colour")
	assert_ne(blue.materials()[0], other_blue.materials()[0], "but materials of their own")


func test_the_boss_stands_taller_and_lifts_its_bar() -> void:
	var boss: UnitView = autofree(UnitView.new())
	boss.setup(0, Color.PURPLE, 60, false, {}, &"archmage")
	var hero: UnitView = autofree(UnitView.new())
	hero.setup(1, Color.BLUE, 30, false, {}, &"knight")
	assert_gt(boss.body.figure().top, hero.body.figure().top)
	assert_gt(boss.bar.position.y, hero.bar.position.y, "the bar clears the lich's hat")


func test_paint_tints_flashes_and_fades_every_part_but_keeps_the_glow() -> void:
	var figure: Figure = autofree(Figure.build(&"archmage", Color(0.4, 0.2, 0.8)))
	var materials: Array[StandardMaterial3D] = figure.materials()
	figure.paint(Color.CYAN, 1.0, 0.0, 1.0)
	for material: StandardMaterial3D in materials:
		assert_eq(material.albedo_color, Color.CYAN, "a full tint colours every part")
	figure.set_transparent(true)
	figure.paint(Color.CYAN, 0.0, 1.0, 0.25)
	var glows: Array[float] = []
	for index: int in materials.size():
		assert_almost_eq(materials[index].albedo_color.a, 0.25, 0.001, "every part fades together")
		if not figure.glowing(index):
			assert_eq(materials[index].emission, Color.WHITE, "a flash glows white")
			assert_gt(materials[index].emission_energy_multiplier, 0.0)
		else:
			glows.append(materials[index].emission_energy_multiplier)
	assert_false(glows.is_empty(), "the lich's eyes glow")
	figure.paint(Color.CYAN, 0.0, 0.0, 1.0)
	figure.warn(0.5)
	for index: int in materials.size():
		if not figure.glowing(index):
			assert_true(materials[index].emission.is_equal_approx(UnitBody.LOW_COLOR), "the rest flickers red")


func test_the_body_rests_back_to_its_own_colours_and_idles() -> void:
	var body: UnitBody = autofree(UnitBody.new())
	body.setup(Color.BLUE, &"knight")
	var material: StandardMaterial3D = body.figure().materials()[0]
	assert_eq(body.figure().animation(), Figure.IDLE, "it idles from the start")
	body.flash = 1.0
	body.fade = 0.3
	assert_almost_eq(material.albedo_color.a, 0.3, 0.001)
	assert_gt(material.emission_energy_multiplier, 0.0)
	body.figure().act(&"die")
	assert_eq(body.figure().animation(), &"Death_A")
	body.rest()
	assert_eq(material.albedo_color, Color.WHITE, "rest undoes the fade")
	assert_eq(material.emission_energy_multiplier, 0.0, "and the flash")
	assert_eq(body.figure().animation(), Figure.IDLE, "and gets back up")


func test_torches_hang_on_walls_facing_open_floor() -> void:
	var spots: Array = LairDressing.torch_spots(BOARD)
	assert_eq(spots.size(), 6, "two on the far wall, two on each side")
	for spot: Array in spots:
		var wall: Vector2i = spot[0]
		var front: Vector2i = wall + (spot[1] as Vector2i)
		assert_eq(BOARD.tile_at(wall), BoardDef.Tile.WALL)
		assert_eq(BOARD.tile_at(front), BoardDef.Tile.FLOOR, "nothing in front of the torch at %s" % wall)


func test_merged_pieces_keep_their_surfaces_materials_and_places() -> void:
	var low := BoxMesh.new()
	var high := BoxMesh.new()
	var red := StandardMaterial3D.new()
	var blue := StandardMaterial3D.new()
	var mesh: ArrayMesh = BoardView.merge([[low, Transform3D.IDENTITY, red],
		[high, Transform3D(Basis.from_scale(Vector3(1.0, 2.0, 1.0)), Vector3(0.0, 2.0, 0.0)), blue]])
	assert_eq(mesh.get_surface_count(), 2)
	assert_eq(mesh.surface_get_material(1), blue)
	assert_almost_eq(mesh.get_aabb().end.y, 3.0, 0.001, "the second piece is stretched and lifted")
