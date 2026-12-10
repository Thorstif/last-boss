class_name Turns
extends RefCounted
## Turn flow. Only the start of a turn exists so far; end_turn and the turn loop come with
## the turn system. Static and pure, like Rules.


## Starts the active unit's turn: it gains its AP allowance plus whatever it banked.
static func start_turn(state: BattleState, events: Array[BattleEvent]) -> void:
	var unit: UnitState = state.active()
	if unit == null:
		return
	unit.ap.start_turn()
	var started := BattleEvent.make(BattleEvent.Kind.TURN_STARTED, unit.id)
	started.result = unit.ap.current
	events.append(started)
