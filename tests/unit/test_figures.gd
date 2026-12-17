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


func test_each_class_plays_clips_of_its_own_and_every_clip_is_baked() -> void:
	var knight: Figure = autofree(Figure.build(&"knight", Color.BLUE))
	assert_eq(knight.clip(&"cast"), &"Melee_1H_Attack_Chop", "the knight swings its sword")
	assert_eq(knight.clip(&"hit"), &"Melee_Block_Hit", "and takes blows on its shield")
	var ranger: Figure = autofree(Figure.build(&"ranger", Color.GREEN))
	assert_eq(ranger.clip(&"idle"), &"Ranged_Bow_Idle", "the ranger rests its bow, string up")
	assert_eq(ranger.clip(&"cast"), &"Ranged_Bow_Release")
	for kind: StringName in [&"knight", &"ranger", &"cleric", &"archmage", &"stranger"]:
		var figure: Figure = autofree(Figure.build(kind, Color.BLUE))
		for action: StringName in Figure.CLIPS:
			assert_true(Figure.ANIMATIONS.has_animation(figure.clip(action)), "%s %s is baked" % [kind, action])
			assert_gt(figure.length(action), 0.0)


func test_staffs_stand_head_up_in_an_idle_hand() -> void:
	for kind: StringName in [&"cleric", &"archmage"]:
		var figure: Figure = add_child_autofree(Figure.build(kind, Color.BLUE))
		var up: Vector3 = _held_axis(figure, "handslot.r", Vector3.UP)
		assert_gt(up.y, 0.9, "%s's staff points up, its head on top" % kind)


func test_the_bows_string_faces_the_archer_at_full_draw() -> void:
	var ranger: Figure = add_child_autofree(Figure.build(&"ranger", Color.GREEN))
	ranger.act(&"cast")  # looses from full draw
	var grip: Vector3 = _held_point(ranger, "handslot.l", Vector3.ZERO, 0.0)
	var string: Vector3 = _held_point(ranger, "handslot.l", Vector3(-0.8, 0.0, 0.0), 0.0)
	assert_lt(string.z, grip.z - 0.15, "the string is between the archer and the grip, not beyond it")


func test_the_shield_rests_outside_the_forearm_not_around_the_fist() -> void:
	var knight: Figure = autofree(Figure.build(&"knight", Color.BLUE))
	var hand: BoneAttachment3D = _hand(knight, "handslot.l")
	assert_gt((hand.get_child(0) as Node3D).position.z, 0.1, "pushed out along its face")


func test_the_clerics_staff_crystals_shine_holy_gold() -> void:
	var cleric: Figure = autofree(Figure.build(&"cleric", Color.BLUE))
	var atlas: Image = cleric.materials()[0].albedo_texture.get_image()
	var crystal: Color = atlas.get_pixel(int(6.5 * atlas.get_width() / 8.0), int(2.3 * atlas.get_height() / 4.0))
	assert_almost_eq(crystal.h, Color(1.0, 0.86, 0.42).h, 0.03, "gold, not KayKit's green")


func test_the_boss_is_a_size_up_and_stands_toward_the_front_of_its_tile() -> void:
	var boss: Figure = autofree(Figure.build(&"archmage", Color.PURPLE))
	var hero: Figure = autofree(Figure.build(&"cleric", Color.BLUE))
	assert_almost_eq(boss.get_child(0).scale.x / Figure.MODEL_SCALE, 1.3, 0.001)
	assert_almost_eq(hero.get_child(0).scale.x / Figure.MODEL_SCALE, Figure.HERO_SIZE, 0.001,
		"heroes are a little bigger than the base scale too, but still smaller than the boss")
	assert_gt(boss.stand.z, 0.0, "nudged toward the camera")
	var body: UnitBody = add_child_autofree(UnitBody.new())
	body.setup(Color.PURPLE, &"archmage")
	await wait_frames(1)
	assert_almost_eq(body.figure().position.z, boss.stand.z, 0.001)
	assert_almost_eq(body.get_child(0).position.z, boss.stand.z, 0.001, "its shadow comes along")


func test_the_boss_hat_is_trimmed_smaller_around_a_crown_left_as_is() -> void:
	var lich: Node = Figure.LICH.instantiate()
	var plain: MeshInstance3D = _part(lich, "Skeleton_Mage_Hat")
	var figure: Figure = add_child_autofree(Figure.build(&"archmage", Color.PURPLE))
	var worn: MeshInstance3D = _part(figure, "Skeleton_Mage_Hat")
	assert_lt(worn.get_aabb().size.x, plain.get_aabb().size.x * 0.95, "a narrower brim")
	assert_lt(worn.get_aabb().end.y, plain.get_aabb().end.y * 0.9, "a lower tip")
	var before: PackedVector3Array = (plain.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var after: PackedVector3Array = (worn.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var crown: int = 0
	for i: int in before.size():
		var point: Vector3 = before[i]
		if Vector2(point.x, point.z).length() <= Figure.HAT_CROWN and point.y <= Figure.HAT_BAND:
			crown += 1
			assert_eq(after[i], point, "the crown around the skull is untouched, so the skull stays inside")
	assert_gt(crown, 20)
	lich.free()


func test_a_body_turns_the_short_way_and_keeps_facing_there() -> void:
	var body: UnitBody = add_child_autofree(UnitBody.new())
	body.setup(Color.BLUE, &"knight")
	assert_almost_eq(body.facing(), 0.0, 0.001, "a new figure faces +z")
	body.face(Vector3(1.0, 0.5, 0.0), 0.0)
	assert_almost_eq(body.facing(), PI / 2.0, 0.001, "height is ignored")
	body.face(Vector3(0.0, 0.0, -1.0), 0.0)
	body.face(Vector3(-0.01, 0.0, -1.0), 0.0)
	assert_almost_eq(absf(body.facing()), PI, 0.02, "across the back, not all the way round")
	body.face(Vector3.ZERO, 0.0)
	assert_almost_eq(absf(body.facing()), PI, 0.02, "nowhere to face: it stays put")
	body.rest()
	assert_almost_eq(absf(body.facing()), PI, 0.02, "resting keeps the facing")
	body.face(Vector3.RIGHT)
	await wait_seconds(UnitBody.TURN_SECONDS + 0.1)
	assert_almost_eq(body.facing(), PI / 2.0, 0.01, "turning takes a moment")


func test_a_dying_body_reports_where_it_fell_off_its_tile() -> void:
	var body: UnitBody = add_child_autofree(UnitBody.new())
	body.setup(Color.BLUE, &"knight")
	watch_signals(body)
	body.topple(0.4, 1.0)
	await wait_seconds(0.3)
	assert_signal_emitted(body, "fell", "it hits the floor partway through, before it fades")
	var where: Vector3 = get_signal_parameters(body, "fell")[0]
	assert_almost_eq(where.y, 0.0, 0.001, "on the floor")
	assert_gt(Vector2(where.x, where.z).length(), 0.15, "away from where it stood: it fell over")


func test_a_unit_walks_facing_each_step_then_idles() -> void:
	var view: UnitView = add_child_autofree(UnitView.new())
	view.setup(1, Color.BLUE, 30, false, {}, &"knight")
	var path: Array[Vector3] = [Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, -1.0)]
	var walk: Callable = func() -> void: await view.move_along(path)
	walk.call()
	await wait_frames(3)
	assert_eq(view.body.figure().animation(), &"Walking_A", "walking while moving")
	await wait_seconds(0.5)
	assert_almost_eq(view.body.facing(), PI / 2.0, 0.01, "facing the last step (+x)")
	assert_eq(view.body.figure().animation(), &"Idle_A", "and idles once there")
	view.body.figure().walk(true)
	view.body.figure().act(&"cast")
	assert_eq(view.body.figure().animation(), &"Melee_1H_Attack_Chop", "an action interrupts a walk")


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
	assert_eq(body.figure().animation(), &"Idle_A", "it idles from the start")
	body.flash = 1.0
	body.fade = 0.3
	assert_almost_eq(material.albedo_color.a, 0.3, 0.001)
	assert_gt(material.emission_energy_multiplier, 0.0)
	body.figure().act(&"die")
	assert_eq(body.figure().animation(), &"Death_A")
	body.rest()
	assert_eq(material.albedo_color, Color.WHITE, "rest undoes the fade")
	assert_eq(material.emission_energy_multiplier, 0.0, "and the flash")
	assert_eq(body.figure().animation(), &"Idle_A", "and gets back up")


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


func _part(model: Node, part: String) -> MeshInstance3D:
	return model.find_children(part, "MeshInstance3D", true, false)[0] as MeshInstance3D


func _hand(figure: Figure, bone: String) -> BoneAttachment3D:
	for node: Node in figure.find_children("*", "BoneAttachment3D", true, false):
		if (node as BoneAttachment3D).bone_name == bone:
			return node
	return null


## Where a point on a held item (its own units) sits in the figure's space, `seconds` into the
## clip playing now.
func _held_point(figure: Figure, bone: String, point: Vector3, seconds: float) -> Vector3:
	var player: AnimationPlayer = figure.find_children("*", "AnimationPlayer", true, false)[0]
	player.seek(seconds, true)
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	var pose: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	var held: Node3D = _hand(figure, bone).get_child(0)
	return figure.global_transform.affine_inverse() * skeleton.global_transform * pose * held.transform * point


## Where a held item's local `axis` points, in the figure's space, part way through its idle.
func _held_axis(figure: Figure, bone: String, axis: Vector3) -> Vector3:
	var player: AnimationPlayer = figure.find_children("*", "AnimationPlayer", true, false)[0]
	player.seek(0.3, true)
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	var pose: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	var held: Node3D = _hand(figure, bone).get_child(0)
	var to_figure: Transform3D = figure.global_transform.affine_inverse() * skeleton.global_transform * pose
	return ((to_figure.basis * held.basis) * axis).normalized()

