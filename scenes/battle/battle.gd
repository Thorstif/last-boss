class_name Battle
extends Node3D
## Battle scene root. Owns the BattleState, turns taps into commands for the rules in
## scripts/core, and hands the resulting events to the presenter to animate. It holds no
## rules itself: what is reachable, what a move costs and whether it is legal all come from Rules.
##
## Input: tap a violet tile to preview the walk and its AP cost, tap the same tile again to go.
## Tapping anywhere else clears the preview.

enum InputState { IDLE, MOVE_PREVIEW, LOCKED }

const LAYER_REACH: StringName = &"reach"
const LAYER_PATH: StringName = &"path"
const REACH_COLOR: Color = Color(0.60, 0.30, 1.0, 0.28)
const PATH_COLOR: Color = Color(0.80, 0.92, 1.0, 0.75)
## The boss is always unit 0 (see BattleSetup).
const BOSS_ID: int = 0

@export var board: BoardDef
@export var boss_def: UnitDef
@export var hero_defs: Array[UnitDef] = []
## Seeds the tie-breaks in turn order; all battle randomness comes from this.
@export var rng_seed: int = 1

var _state: BattleState
var _input_state: InputState = InputState.IDLE
## The tile a previewed move would end on, when in MOVE_PREVIEW.
var _preview_target: Vector2i = Vector2i.ZERO
var _preview_path: Array[Vector2i] = []
var _presenter: EventPresenter

@onready var _board_view: BoardView = %BoardView
@onready var _camera: BoardCamera = %Camera
@onready var _status: Label = %StatusLabel
@onready var _cancel_button: Button = %CancelButton
@onready var _end_turn_button: Button = %EndTurnButton


func _ready() -> void:
	if board == null:
		push_error("Battle has no BoardDef assigned")
		board = BoardDef.new()
	if boss_def == null:
		push_error("Battle has no boss UnitDef assigned")
		boss_def = UnitDef.new()
	_board_view.show_board(board)
	get_viewport().size_changed.connect(_frame_camera)
	_frame_camera()

	_presenter = EventPresenter.new()
	_presenter.setup(_board_view)
	_presenter.finished.connect(_on_presenter_finished)
	add_child(_presenter)

	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	_state = BattleSetup.encounter(board, boss_def, hero_defs, rng)
	var opening: Array[BattleEvent] = Rules.begin(_state)
	_pass_hero_turns(opening)
	for unit: UnitState in _state.units:
		_spawn_view(unit)
	_cancel_button.pressed.connect(_cancel_preview)
	_end_turn_button.pressed.connect(_on_end_turn_pressed)
	_show_reach()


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
	var units: Array = []
	for unit: UnitState in _state.units:
		units.append({
			"id": unit.id,
			"name": unit.def.display_name,
			"team": unit.team,
			"cell": [unit.pos.x, unit.pos.y],
			"hp": unit.hp,
		})
	var boss: UnitState = _state.unit(BOSS_ID)
	var preview: Array = []
	for step: Vector2i in _preview_path:
		preview.append([step.x, step.y])
	return {
		"board": {
			"width": board.width,
			"height": board.height,
			"throne": [board.throne.x, board.throne.y],
			"doors": doors,
			"pillars": pillars,
		},
		"turn_owner": "boss" if _state.active().team == Team.BOSS else "hero",
		"round": _state.round_number,
		"turn_order": _state.turn_order.duplicate(),
		"boss_ap": boss.ap.current,
		"ap": {
			"current": boss.ap.current,
			"maximum": boss.ap.maximum,
			"banked": boss.ap.banked,
			"move_pool": boss.ap.move_pool,
		},
		"units": units,
		"input_state": InputState.keys()[_input_state],
		"preview": preview,
		"animating": _presenter.playing,
	}


## Window-pixel size and centre of each action button, so scenarios can tap them and check
## they are big enough for a finger.
func debug_buttons() -> Dictionary:
	var visible: Vector2 = get_viewport().get_visible_rect().size
	var scale: Vector2 = Vector2(get_window().size) / visible
	var found: Dictionary = {}
	for button: Button in [_cancel_button, _end_turn_button]:
		var rect: Rect2 = button.get_global_rect()
		var centre: Vector2 = (rect.position + rect.size * 0.5) * scale
		found[String(button.name)] = {
			"size": [rect.size.x * scale.x, rect.size.y * scale.y],
			"center": [centre.x, centre.y],
			"disabled": button.disabled,
		}
	return found


## A cell's centre in viewport coordinates (the stretched canvas, not the window), so
## scenarios and the bridge never hard-code positions. Use debug_cell_to_window to tap it.
func debug_cell_to_screen(x: int, y: int) -> Vector2:
	return _camera.unproject_position(_board_view.cell_to_world(Vector2i(x, y)))


## The same point in window pixels: what DevInput.tap expects and what screenshots use.
func debug_cell_to_window(x: int, y: int) -> Vector2:
	var visible: Vector2 = get_viewport().get_visible_rect().size
	var scale: Vector2 = Vector2(get_window().size) / visible
	return debug_cell_to_screen(x, y) * scale


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or button.pressed:
		return
	var cell: Variant = _cell_at_screen(button.position)
	if cell != null:
		_on_cell_tapped(cell as Vector2i)


func _on_cell_tapped(cell: Vector2i) -> void:
	if _input_state == InputState.LOCKED:
		return
	var boss_id: int = BOSS_ID
	if not Rules.reachable_tiles(_state, boss_id).has(cell):
		_cancel_preview()
		return
	if _input_state == InputState.MOVE_PREVIEW and cell == _preview_target:
		_confirm_move(boss_id)
		return
	_preview_target = cell
	_preview_path = Rules.path_for(_state, boss_id, cell)
	_input_state = InputState.MOVE_PREVIEW
	_board_view.show_tiles(LAYER_PATH, _preview_path, PATH_COLOR)
	_update_status()


func _confirm_move(unit_id: int) -> void:
	var command := MoveCommand.create(unit_id, _preview_path)
	var events: Array[BattleEvent] = Rules.apply(_state, command)
	_lock_and_play(events)


func _on_end_turn_pressed() -> void:
	if _input_state == InputState.LOCKED:
		return
	var events: Array[BattleEvent] = Rules.apply(_state, EndTurnCommand.create(BOSS_ID))
	_pass_hero_turns(events)
	_lock_and_play(events)


## Until the hero AI exists (roadmap item 8), every hero turn is a pass.
func _pass_hero_turns(events: Array[BattleEvent]) -> void:
	while _state.winner() == Team.NONE and _state.active().team != Team.BOSS:
		events.append_array(Rules.apply(_state, EndTurnCommand.create(_state.active().id)))


func _lock_and_play(events: Array[BattleEvent]) -> void:
	_input_state = InputState.LOCKED
	_preview_path = []
	_clear_highlights()
	_update_status()
	_presenter.play(events)


func _on_presenter_finished() -> void:
	_input_state = InputState.IDLE
	_show_reach()


func _cancel_preview() -> void:
	_input_state = InputState.IDLE
	_preview_path = []
	_board_view.clear_tiles(LAYER_PATH)
	_update_status()


func _show_reach() -> void:
	var reach: Array[Vector2i] = []
	reach.assign(Rules.reachable_tiles(_state, BOSS_ID).keys())
	_board_view.show_tiles(LAYER_REACH, reach, REACH_COLOR)
	_board_view.clear_tiles(LAYER_PATH)
	_update_status()


func _clear_highlights() -> void:
	_board_view.clear_tiles(LAYER_REACH)
	_board_view.clear_tiles(LAYER_PATH)


func _update_status() -> void:
	var boss: UnitState = _state.unit(BOSS_ID)
	var text: String = "Round %d   AP %d/%d" % [_state.round_number, boss.ap.current, boss.ap.maximum]
	if boss.ap.move_pool > 0:
		text += "   free steps %d" % boss.ap.move_pool
	if _input_state == InputState.MOVE_PREVIEW:
		var cost: int = boss.ap.move_cost(_preview_path.size(), boss.move_rate())
		text += "\nMove %d steps for %d AP. Tap again to go." % [_preview_path.size(), cost]
	else:
		text += "\nTap a violet tile to move."
	_status.text = text
	_cancel_button.disabled = _input_state != InputState.MOVE_PREVIEW
	_end_turn_button.disabled = _input_state == InputState.LOCKED


func _spawn_view(unit: UnitState) -> void:
	var view := UnitView.new()
	view.setup(unit.id, unit.def.color)
	_board_view.add_child(view)
	view.position = _board_view.cell_to_world(unit.pos)
	_presenter.register(view)


## The board cell under a window position, or null if the ray misses the floor or the board.
func _cell_at_screen(screen: Vector2) -> Variant:
	var origin: Vector3 = _camera.project_ray_origin(screen)
	var direction: Vector3 = _camera.project_ray_normal(screen)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
	if hit == null:
		return null
	var cell: Vector2i = _board_view.world_to_cell(hit as Vector3)
	return cell if board.in_bounds(cell) else null


func _frame_camera() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = viewport_size.x / maxf(viewport_size.y, 1.0)
	_camera.frame(_board_view.centre(), _board_view.board_size(), BoardView.WALL_HEIGHT, aspect)
