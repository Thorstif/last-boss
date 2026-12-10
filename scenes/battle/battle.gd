class_name Battle
extends Node3D
## Battle scene root. Renders the board and (later) forwards input to the rules in
## scripts/core. It holds no rules itself.

@export var board: BoardDef

@onready var _board_view: BoardView = %BoardView
@onready var _camera: BoardCamera = %Camera


func _ready() -> void:
	if board == null:
		push_error("Battle has no BoardDef assigned")
		board = BoardDef.new()
	_board_view.show_board(board)
	get_viewport().size_changed.connect(_frame_camera)
	_frame_camera()


## What scenario traces and the dev bridge record at each step.
func debug_state() -> Dictionary:
	var pillars: Array = []
	for y: int in board.height:
		for x: int in board.width:
			if board.tile_at(Vector2i(x, y)) == BoardDef.Tile.PILLAR:
				pillars.append([x, y])
	var doors: Array = []
	for door: Vector2i in board.doors:
		doors.append([door.x, door.y])
	return {
		"board": {
			"width": board.width,
			"height": board.height,
			"throne": [board.throne.x, board.throne.y],
			"doors": doors,
			"pillars": pillars,
		},
	}


## Window pixels of a cell's centre, so scenarios and the bridge never hard-code positions.
func debug_cell_to_screen(x: int, y: int) -> Vector2:
	return _camera.unproject_position(_board_view.cell_to_world(Vector2i(x, y)))


func _frame_camera() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = viewport_size.x / maxf(viewport_size.y, 1.0)
	_camera.frame(_board_view.centre(), _board_view.board_size(), BoardView.WALL_HEIGHT, aspect)
