extends GutTest
## The battle scene's board view: cell <-> world conversion and the screen mapping.

const BATTLE := preload("res://scenes/battle/battle.tscn")
const ROOM: BoardDef = preload("res://data/boards/boss_room.tres")

var _battle: Battle


func before_each() -> void:
	_battle = BATTLE.instantiate() as Battle
	add_child_autofree(_battle)
	await wait_frames(2)


func test_debug_state_describes_the_board() -> void:
	var board: Dictionary = _battle.debug_state().get("board", {})
	assert_eq(board.get("width"), 9)
	assert_eq(board.get("height"), 11)
	assert_eq(board.get("throne"), [4, 2])
	assert_eq(board.get("doors"), [[3, 10], [4, 10], [5, 10]])
	assert_eq((board.get("pillars", []) as Array).size(), 5)


func test_cell_to_world_round_trips_for_every_cell() -> void:
	var view: BoardView = _battle.get_node("%BoardView")
	for y: int in 11:
		for x: int in 9:
			var cell := Vector2i(x, y)
			assert_eq(view.world_to_cell(view.cell_to_world(cell)), cell, "cell %s" % cell)


func test_neighbouring_cells_are_one_world_unit_apart() -> void:
	var view: BoardView = _battle.get_node("%BoardView")
	var origin: Vector3 = view.cell_to_world(Vector2i(3, 3))
	assert_almost_eq(origin.distance_to(view.cell_to_world(Vector2i(4, 3))), 1.0, 0.001)
	assert_almost_eq(origin.distance_to(view.cell_to_world(Vector2i(3, 4))), 1.0, 0.001)


func test_world_to_cell_maps_a_point_inside_a_cell() -> void:
	var view: BoardView = _battle.get_node("%BoardView")
	var centre: Vector3 = view.cell_to_world(Vector2i(5, 6))
	assert_eq(view.world_to_cell(centre + Vector3(0.4, 0.0, -0.4)), Vector2i(5, 6))
	assert_eq(view.world_to_cell(centre + Vector3(0.6, 0.0, 0.0)), Vector2i(6, 6))


func test_throne_is_drawn_below_the_door_and_columns_run_left_to_right() -> void:
	var throne: Vector2 = _battle.debug_cell_to_screen(4, 2)
	var door: Vector2 = _battle.debug_cell_to_screen(4, 10)
	assert_gt(throne.y, door.y, "the boss is at the bottom of the screen, the entrance at the top")
	assert_almost_eq(throne.x, door.x, 0.5, "same column, same screen x")
	assert_lt(_battle.debug_cell_to_screen(0, 5).x, _battle.debug_cell_to_screen(8, 5).x)


func test_every_floor_cell_and_the_gateway_is_on_screen() -> void:
	var visible: Rect2 = _battle.get_viewport().get_visible_rect()
	for y: int in range(1, 11):  # row 0 is the low wall nearest the camera; the side walls may run off
		for x: int in range(1, 8):
			var pos: Vector2 = _battle.debug_cell_to_screen(x, y)
			assert_true(visible.has_point(pos), "cell (%d, %d) at %s is off screen" % [x, y, pos])


func test_columns_are_at_least_43_px_wide_on_a_390_px_phone() -> void:
	# The design's tap-target floor: about 43 px per column at 390 px wide (390 / 9).
	var camera := BoardCamera.new()
	add_child_autofree(camera)
	var view: BoardView = _battle.get_node("%BoardView")
	var aspect: float = 390.0 / 844.0
	camera.frame(view.centre(), view.board_size(), BoardView.WALL_HEIGHT, aspect)
	var pixels_per_tile: float = 844.0 / camera.size
	assert_gte(pixels_per_tile, 43.0)


func test_walls_face_the_floor() -> void:
	var view: BoardView = _battle.get_node("%BoardView")
	var grid: GridMap = view.get_node("%Grid")
	# The far wall (board row 10, GridMap row 0) faces the camera (+z); the left wall faces +x.
	var far: Basis = grid.get_basis_with_orthogonal_index(grid.get_cell_item_orientation(Vector3i(1, 1, 0)))
	assert_almost_eq((far * Vector3.BACK).z, 1.0, 0.001)
	var left: Basis = grid.get_basis_with_orthogonal_index(grid.get_cell_item_orientation(Vector3i(0, 1, 5)))
	assert_almost_eq((left * Vector3.BACK).x, 1.0, 0.001)
	assert_eq(grid.get_cell_item(Vector3i(0, 1, 0)), BoardView.Item.CORNER, "a corner is a post joining two faces")
	for cell: Vector3i in grid.get_used_cells():
		assert_true(ROOM.in_bounds(Vector2i(cell.x, cell.z)), "nothing drawn beyond the walls (%s)" % cell)
	for door: Vector2i in ROOM.doors:
		for layer: int in 2:
			var cell := Vector3i(door.x, layer, ROOM.height - 1 - door.y)
			assert_eq(grid.get_cell_item(cell), GridMap.INVALID_CELL_ITEM, "the gateway is open onto the dark")
	assert_eq(view.torch_count(), 6)


func test_the_boss_awaits_the_heroes_facing_the_doors_and_turns_to_cast() -> void:
	var board: BoardView = _battle.get_node("%BoardView")
	var boss: UnitView = _view_of(Battle.BOSS_ID)
	var throne: Vector3 = board.cell_to_world(Vector2i(4, 2))
	var doors: Vector3 = board.cell_to_world(Vector2i(4, 10)) - throne
	assert_almost_eq(boss.body.facing(), wrapf(atan2(doors.x, doors.z), -PI, PI), 0.01, "toward the doors")
	var presenter: EventPresenter = _battle.get("_presenter")
	var cast := BattleEvent.make(BattleEvent.Kind.ABILITY_CAST, Battle.BOSS_ID)
	cast.ref = (presenter.get("_abilities") as Dictionary).keys()[0]
	cast.tiles = [Vector2i(7, 2)]
	await presenter.play([cast])
	var aim: Vector3 = board.cell_to_world(Vector2i(7, 2)) - throne
	assert_almost_eq(boss.body.facing(), wrapf(atan2(aim.x, aim.z), -PI, PI), 0.01, "toward what it cast at")


func test_the_music_follows_whose_turn_it_is_and_pending_wind_ups() -> void:
	var presenter: EventPresenter = _battle.get("_presenter")
	var hero: int = -1
	for id: int in (presenter.get("_views") as Dictionary):
		if id != Battle.BOSS_ID:
			hero = id
	var turn := BattleEvent.make(BattleEvent.Kind.TURN_STARTED, hero)
	var windup := BattleEvent.make(BattleEvent.Kind.WINDUP_DECLARED, hero)
	windup.ref = &"strike"
	var state: BattleState = _battle.get("_state")
	state.unit(hero).windup_ability = &"strike"  # the state matches what is shown
	await presenter.play([turn, windup])
	assert_eq(GameSounds.music_mood(), &"danger", "a wind-up pending: the dread layer")
	state.unit(hero).windup_ability = &""
	await presenter.play([BattleEvent.make(BattleEvent.Kind.WINDUP_CANCELLED, hero)])
	assert_eq(GameSounds.music_mood(), &"heroes", "interrupted: back to the heroes' turn")
	await presenter.play([BattleEvent.make(BattleEvent.Kind.TURN_STARTED, Battle.BOSS_ID)])
	assert_eq(GameSounds.music_mood(), &"plan", "your turn")
	GameSounds.set_mood(&"calm")


func test_the_portcullis_rises_for_the_heroes_and_slams_shut_behind_them() -> void:
	var board: BoardView = _battle.get_node("%BoardView")
	assert_true(board.gate_down(), "shut when nobody is coming in")
	var presenter: EventPresenter = _battle.get("_presenter")
	var state: BattleState = _battle.get("_state")
	presenter.stage_entrance(state.living(Team.HERO), ROOM)
	assert_false(board.gate_down(), "up while the party waits outside")
	presenter.enter()
	await wait_seconds(0.3)
	assert_false(board.gate_down(), "still up while they walk in")
	await wait_until(func() -> bool: return board.gate_down(), 3.0)
	assert_true(board.gate_down(), "down once the last one is in")
	assert_true(presenter.cues.has("portcullis"))


func test_heroes_wait_unseen_in_the_dark_and_step_out_of_it_through_the_gateway() -> void:
	var presenter: EventPresenter = _battle.get("_presenter")
	var state: BattleState = _battle.get("_state")
	var heroes: Array[UnitState] = state.living(Team.HERO)
	var views: Dictionary = presenter.get("_views")
	presenter.stage_entrance(heroes, ROOM)
	for hero: UnitState in heroes:
		assert_false(views[hero.id].visible, "%s waits out of sight" % hero.def.display_name)
	presenter.enter()
	await wait_seconds((EventPresenter.ENTER_OUTSIDE - 1) * UnitView.STEP_SECONDS)
	assert_false(views[heroes[0].id].visible, "the first is still beyond the gateway")
	await wait_seconds(UnitView.STEP_SECONDS + 0.05)
	assert_true(views[heroes[0].id].visible, "and shows as it stands in the gateway")
	await presenter.play([])
	for hero: UnitState in heroes:
		assert_true(views[hero.id].visible, "%s is in, and seen" % hero.def.display_name)


func test_a_pillar_fades_while_a_unit_stands_behind_it_and_only_then() -> void:
	var occluders: Occluders = (_battle.get_node("%BoardView") as BoardView).occluders()
	assert_eq(occluders.count(), 5, "the five pillars")
	_battle.debug_set_hero_ai(false)
	_battle.debug_place_unit(1, 4, 6)  # behind the middle pillar (4, 5)
	_battle.debug_place_unit(2, 4, 4)  # in front of it: hides nothing
	await wait_seconds(Occluders.FADE_SECONDS + 0.1)
	assert_eq(occluders.faded(), [Vector2i(4, 5)] as Array[Vector2i])
	var pillar: MeshInstance3D = occluders.get_node("Piece_4_5")
	var material := pillar.get_surface_override_material(0) as StandardMaterial3D
	assert_almost_eq(material.albedo_color.a, Occluders.FADED_ALPHA, 0.01, "see-through")
	_battle.debug_place_unit(1, 3, 6)
	await wait_seconds(Occluders.FADE_SECONDS + 0.1)
	assert_eq(occluders.faded(), [] as Array[Vector2i], "and solid again once nobody is behind it")
	assert_eq(material.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "opaque, casting its shadow")


func test_acting_before_the_heroes_are_in_shuts_the_portcullis_at_once() -> void:
	var board: BoardView = _battle.get_node("%BoardView")
	var presenter: EventPresenter = _battle.get("_presenter")
	var state: BattleState = _battle.get("_state")
	presenter.stage_entrance(state.living(Team.HERO), ROOM)
	presenter.enter()
	await presenter.play([])
	await wait_seconds(EventPresenter.GATE_SECONDS + 0.25)
	assert_true(board.gate_down(), "the heroes snap in and the gate drops behind them")


func test_spell_buttons_show_upgraded_costs_in_later_fights() -> void:
	var bolt: Button = _battle.find_child("Ability_arcane_bolt", true, false)
	assert_string_contains(bolt.text, "2 AP")
	_battle.debug_jump(1, ["overcharge"])  # Arcane Bolt: +1 AP
	await wait_process_frames(2)
	assert_string_contains(bolt.text, "3 AP", "the button shows what the spell now costs")
	_battle.get("_state").unit(Battle.BOSS_ID).ap.current = 2
	_battle.call("_update_status")
	assert_true(bolt.disabled, "and greys out when that is more than the AP left")


func test_aiming_a_tap_on_a_heros_body_reaches_the_hero_and_a_wild_tap_does_not() -> void:
	var board: BoardView = _battle.get_node("%BoardView")
	var camera: Camera3D = _battle.get_node("%Camera")
	var state: BattleState = _battle.get("_state")
	var hero: UnitState = state.living(Team.HERO)[0]
	var feet: Vector3 = board.cell_to_world(hero.pos)
	var head: Vector2 = camera.unproject_position(feet + Vector3.UP * 0.8)
	var under: Variant = TapAim.cell_at(camera, board, ROOM, head)
	assert_ne(under, hero.pos, "the head is drawn over the tile behind the hero")
	var targets: Array[Vector2i] = [hero.pos]
	var occupied: Callable = func(cell: Vector2i) -> bool: return state.unit_at(cell) != null
	assert_eq(TapAim.aim(camera, board, head, targets, occupied, under), hero.pos, "aim assist finds the hero")
	var beside: Vector2 = camera.unproject_position(feet + Vector3(0.45, 0.0, 0.2))
	assert_eq(TapAim.aim(camera, board, beside, targets, occupied, null), hero.pos, "so does a near miss")
	var wild: Vector2 = camera.unproject_position(feet + Vector3(3.0, 0.0, 0.0))
	assert_eq(TapAim.aim(camera, board, wild, targets, occupied, null), null, "three tiles off is not aiming at it")


func test_taps_land_on_floor_and_pillars_but_not_on_walls_or_beyond() -> void:
	var board: BoardView = _battle.get_node("%BoardView")
	var camera: Camera3D = _battle.get_node("%Camera")
	for y: int in ROOM.height:
		for x: int in ROOM.width:
			var cell := Vector2i(x, y)
			var tap: Vector2 = camera.unproject_position(board.cell_to_world(cell))
			var wall: bool = ROOM.tile_at(cell) == BoardDef.Tile.WALL
			assert_eq(TapAim.cell_at(camera, board, ROOM, tap), null if wall else cell, "a tap on %s" % cell)
	var beyond: Vector2 = camera.unproject_position(board.cell_to_world(Vector2i(-2, 5)))
	assert_eq(TapAim.cell_at(camera, board, ROOM, beyond), null, "nor past the board's edge")


func _view_of(unit_id: int) -> UnitView:
	for node: Node in _battle.find_children("*", "", true, false):
		if node is UnitView and (node as UnitView).unit_id == unit_id:
			return node
	return null
