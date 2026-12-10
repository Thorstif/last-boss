class_name EventPresenter
extends Node
## Plays what the rules reported, in order, as animation. The rules have long finished by
## the time anything here runs, so this never decides anything.

signal finished

var playing: bool = false

var _board_view: BoardView
var _views: Dictionary[int, UnitView] = {}


func setup(board_view: BoardView) -> void:
	_board_view = board_view


func register(view: UnitView) -> void:
	_views[view.unit_id] = view


func play(events: Array[BattleEvent]) -> void:
	playing = true
	for event: BattleEvent in events:
		await _play_one(event)
	playing = false
	finished.emit()


func _play_one(event: BattleEvent) -> void:
	match event.kind:
		BattleEvent.Kind.UNIT_MOVED:
			var points: Array[Vector3] = []
			for tile: Vector2i in event.tiles:
				points.append(_board_view.cell_to_world(tile))
			await _views[event.unit_id].move_along(points)
		_:
			pass
