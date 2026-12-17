class_name TestBoards
extends RefCounted
## Test helper: build a BoardDef from a text picture, so a test reads at a glance.
##   '.' floor   '#' wall   'P' pillar   'T' throne (floor)   'D' gateway (wall, where heroes enter)
## Every row must be the same length. Row 0 is the top (the throne end).


static func from_text(rows: Array[String]) -> BoardDef:
	assert(not rows.is_empty(), "a board needs at least one row")
	var board := BoardDef.new(rows[0].length(), rows.size())
	board.doors = []
	for y: int in rows.size():
		var row: String = rows[y]
		assert(row.length() == board.width, "row %d is %d wide, want %d" % [y, row.length(), board.width])
		for x: int in row.length():
			var cell := Vector2i(x, y)
			match row[x]:
				"#":
					board.set_tile(cell, BoardDef.Tile.WALL)
				"P":
					board.set_tile(cell, BoardDef.Tile.PILLAR)
				"T":
					board.throne = cell
				"D":
					board.set_tile(cell, BoardDef.Tile.WALL)
					board.doors.append(cell)
	return board
