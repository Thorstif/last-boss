class_name EventPresenter
extends Node
## Plays what the rules reported, in order, as animation. The rules have long finished by
## the time anything here runs, so this never decides anything.

signal finished

const CAST_SECONDS: float = 0.25
const HIT_SECONDS: float = 0.18

var playing: bool = false

var _board_view: BoardView
var _views: Dictionary[int, UnitView] = {}


func setup(board_view: BoardView) -> void:
	_board_view = board_view


func register(view: UnitView) -> void:
	_views[view.unit_id] = view


## Removes every unit view, for the start of a new encounter.
func clear() -> void:
	for view: UnitView in _views.values():
		view.queue_free()
	_views.clear()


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
		BattleEvent.Kind.ABILITY_CAST:
			await get_tree().create_timer(CAST_SECONDS).timeout
		BattleEvent.Kind.DAMAGE:
			_views[event.unit_id].set_hp(event.result)
			_views[event.unit_id].flash()
			await get_tree().create_timer(HIT_SECONDS).timeout
		BattleEvent.Kind.HEAL:
			_views[event.unit_id].set_hp(event.result)
			await get_tree().create_timer(HIT_SECONDS).timeout
		BattleEvent.Kind.UNIT_DIED:
			_views[event.unit_id].die()
		BattleEvent.Kind.UNIT_TELEPORTED:
			_views[event.unit_id].teleport_to(_board_view.cell_to_world(event.tiles[1]))
			await get_tree().create_timer(HIT_SECONDS).timeout
		BattleEvent.Kind.UNIT_PUSHED:
			await _views[event.unit_id].move_along([_board_view.cell_to_world(event.tiles[1])])
		BattleEvent.Kind.WINDUP_DECLARED, BattleEvent.Kind.WINDUP_RESOLVED:
			await get_tree().create_timer(CAST_SECONDS).timeout
		BattleEvent.Kind.SHIELD_CHANGED:
			_views[event.unit_id].set_shield(event.result)
		BattleEvent.Kind.STATUS_APPLIED:
			_views[event.unit_id].add_status(event.ref)
		BattleEvent.Kind.STATUS_REMOVED:
			_views[event.unit_id].remove_status(event.ref)
		_:
			pass


## The health and status text over a unit, for scenarios.
func label_of(unit_id: int) -> String:
	return _views[unit_id].label_text()


## Test-hook helpers: change a view without playing an event.
func teleport(unit_id: int, point: Vector3) -> void:
	_views[unit_id].teleport_to(point)


func set_hp(unit_id: int, hp: int) -> void:
	_views[unit_id].set_hp(hp)
