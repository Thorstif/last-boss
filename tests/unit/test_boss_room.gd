extends GutTest
## The boss room data (data/boards/boss_room.tres) against the Game Design Document.

const ROOM_PATH := "res://data/boards/boss_room.tres"

## Copied from the design document, "The lair" (row 0 at the throne end).
const DESIGN_LAYOUT: Array[String] = [
	"#########",
	"#.......#",
	"#...T...#",
	"#.P...P.#",
	"#.......#",
	"#...P...#",
	"#.......#",
	"#.P...P.#",
	"#.......#",
	"#.......#",
	"###DDD###",
]

var _room: BoardDef


func before_each() -> void:
	_room = load(ROOM_PATH) as BoardDef


func test_room_matches_the_layout_in_the_design_document() -> void:
	var design := TestBoards.from_text(DESIGN_LAYOUT)
	assert_eq(_room.width, design.width)
	assert_eq(_room.height, design.height)
	assert_eq(_room.tiles, design.tiles, "same walls and pillars on every tile")
	assert_eq(_room.throne, design.throne)
	assert_eq(_room.doors, design.doors)


func test_room_is_9_by_11_with_a_7_by_9_playable_floor() -> void:
	assert_eq(_room.width, 9)
	assert_eq(_room.height, 11)
	var interior: int = 0
	for y: int in range(1, _room.height - 1):
		for x: int in range(1, _room.width - 1):
			if _room.tile_at(Vector2i(x, y)) != BoardDef.Tile.WALL:
				interior += 1
	assert_eq(interior, 7 * 9, "every interior tile is floor or pillar")


func test_throne_is_two_tiles_off_the_back_wall_and_never_cornered() -> void:
	assert_eq(_room.throne.y, 2)
	assert_false(_room.blocks_move(_room.throne), "throne is walkable")
	for dir: Vector2i in Grid.DIRS:
		assert_false(_room.blocks_move(_room.throne + dir), "tile next to the throne: %s" % dir)


func test_the_gateway_is_three_wall_tiles_in_the_bottom_row_opening_onto_floor() -> void:
	assert_eq(_room.doors.size(), 3)
	for door: Vector2i in _room.doors:
		assert_eq(door.y, _room.height - 1)
		assert_true(_room.blocks_move(door), "gateway %s is wall: the portcullis stands there" % door)
		assert_false(_room.blocks_move(door + Vector2i(0, -1)), "with floor in front of %s" % door)


func test_room_has_four_to_six_pillars() -> void:
	var pillars: int = 0
	for y: int in _room.height:
		for x: int in _room.width:
			if _room.tile_at(Vector2i(x, y)) == BoardDef.Tile.PILLAR:
				pillars += 1
	assert_between(pillars, 4, 6)


func test_room_is_mirror_symmetric_left_to_right() -> void:
	for y: int in _room.height:
		for x: int in _room.width:
			var mirrored := Vector2i(_room.width - 1 - x, y)
			assert_eq(
				_room.tile_at(Vector2i(x, y)), _room.tile_at(mirrored),
				"(%d, %d) vs (%d, %d)" % [x, y, mirrored.x, mirrored.y]
			)
	assert_eq(_room.throne.x, (_room.width - 1) / 2, "throne is on the centre column")


func test_every_floor_tile_has_at_least_three_walkable_neighbours() -> void:
	# The document's wording: neighbouring tiles that are walkable. The corner rule is not
	# counted here; it makes (1,3), (7,3), (1,7) and (7,7) have only two legal steps.
	for y: int in _room.height:
		for x: int in _room.width:
			var cell := Vector2i(x, y)
			if _room.blocks_move(cell):
				continue
			var walkable: int = 0
			for dir: Vector2i in Grid.DIRS:
				if not _room.blocks_move(cell + dir):
					walkable += 1
			assert_gte(walkable, 3, "cell %s has only %d walkable neighbours" % [cell, walkable])


func test_no_floor_tile_is_a_dead_end_for_movement() -> void:
	# Stricter than the document: at least two legal steps out of every floor tile.
	for y: int in _room.height:
		for x: int in _room.width:
			var cell := Vector2i(x, y)
			if _room.blocks_move(cell):
				continue
			var exits: int = 0
			for dir: Vector2i in Grid.DIRS:
				if Grid.can_step(_room, cell, dir):
					exits += 1
			assert_gte(exits, 2, "cell %s has only %d legal steps" % [cell, exits])


func test_every_floor_tile_is_reachable_from_the_throne() -> void:
	var reached := Grid.flood(_room, _room.throne, _room.width * _room.height)
	for y: int in _room.height:
		for x: int in _room.width:
			var cell := Vector2i(x, y)
			if not _room.blocks_move(cell):
				assert_true(reached.can_reach(cell), "cell %s is cut off" % cell)


func test_the_floor_inside_every_gateway_is_reachable_from_the_throne() -> void:
	var reached := Grid.flood(_room, _room.throne, _room.width * _room.height)
	for door: Vector2i in _room.doors:
		assert_true(reached.can_reach(door + Vector2i(0, -1)), "inside gateway %s" % door)
