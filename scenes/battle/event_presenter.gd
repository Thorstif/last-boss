class_name EventPresenter
extends Node
## Plays what the rules reported, in order, as animation. The rules have long finished by
## the time anything here runs, so this never decides anything.

signal finished

const CAST_SECONDS: float = 0.25
const HIT_SECONDS: float = 0.18

var playing: bool = false
## Playback speed: 1, 2 or 3 times normal. Rules are untouched; only waits and tweens shrink.
var speed: float = 1.0

var _skipping: bool = false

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
	_skipping = false
	for event: BattleEvent in events:
		await _play_one(event)
	playing = false
	_skipping = false
	finished.emit()


## Jumps to the end of what is playing: every remaining event is shown at once.
func skip() -> void:
	if playing:
		_skipping = true


func _play_one(event: BattleEvent) -> void:
	var view: UnitView = _views.get(event.unit_id)
	match event.kind:
		BattleEvent.Kind.UNIT_MOVED:
			if _skipping:
				view.teleport_to(_board_view.cell_to_world(event.tiles[-1]))
				return
			var points: Array[Vector3] = []
			for tile: Vector2i in event.tiles:
				points.append(_board_view.cell_to_world(tile))
			await view.move_along(points, speed)
		BattleEvent.Kind.ABILITY_CAST, BattleEvent.Kind.WINDUP_DECLARED, BattleEvent.Kind.WINDUP_RESOLVED:
			await _pause(CAST_SECONDS)
		BattleEvent.Kind.DAMAGE:
			view.set_hp(event.result)
			if not _skipping:
				view.flash()
				view.pop_number(event.amount)
			await _pause(HIT_SECONDS)
		BattleEvent.Kind.HEAL:
			view.set_hp(event.result)
			if not _skipping:
				view.pop_number(event.amount, true)
			await _pause(HIT_SECONDS)
		BattleEvent.Kind.UNIT_DIED:
			view.die()
		BattleEvent.Kind.UNIT_TELEPORTED:
			view.teleport_to(_board_view.cell_to_world(event.tiles[1]))
			await _pause(HIT_SECONDS)
		BattleEvent.Kind.UNIT_PUSHED:
			if _skipping:
				view.teleport_to(_board_view.cell_to_world(event.tiles[1]))
				return
			await view.move_along([_board_view.cell_to_world(event.tiles[1])], speed)
		BattleEvent.Kind.SHIELD_CHANGED:
			view.set_shield(event.result)
		BattleEvent.Kind.STATUS_APPLIED:
			view.add_status(event.ref)
		BattleEvent.Kind.STATUS_REMOVED:
			view.remove_status(event.ref)
		_:
			pass


## Waits `seconds` at the current speed, or not at all while skipping.
func _pause(seconds: float) -> void:
	if _skipping:
		return
	await get_tree().create_timer(seconds / speed).timeout


## The health and status text over a unit, for scenarios.
func label_of(unit_id: int) -> String:
	return _views[unit_id].label_text()


## Test-hook helpers: change a view without playing an event.
func teleport(unit_id: int, point: Vector3) -> void:
	_views[unit_id].teleport_to(point)


func set_hp(unit_id: int, hp: int) -> void:
	_views[unit_id].set_hp(hp)


## Puts a unit's view exactly where the state says, with no animation (undo, staging).
func sync(unit: UnitState) -> void:
	var view: UnitView = _views[unit.id]
	view.teleport_to(_board_view.cell_to_world(unit.pos))
	view.set_hp(unit.hp)
	view.set_shield(unit.shield)
	view.set_statuses(unit.statuses.keys())
	view.visible = unit.is_alive()


## How a unit's view differs from the state, or "" when it matches. Debug builds check this
## after every playback, so an event the presenter forgot to show is caught at once.
func mismatch(unit: UnitState) -> String:
	var view: UnitView = _views.get(unit.id)
	if view == null:
		return "unit %d has no view" % unit.id
	if view.visible != unit.is_alive():
		return "unit %d: view %s but the unit is %s" % [
			unit.id, "shown" if view.visible else "hidden", "alive" if unit.is_alive() else "dead"]
	if not unit.is_alive():
		return ""
	var cell: Vector2i = _board_view.world_to_cell(view.position)
	if cell != unit.pos:
		return "unit %d: view on %s, state on %s" % [unit.id, cell, unit.pos]
	if view.shown_hp() != unit.hp:
		return "unit %d: view shows %d health, state has %d" % [unit.id, view.shown_hp(), unit.hp]
	return ""
