class_name EndTurnCommand
extends Command
## Give up the rest of the turn. Unspent AP is banked as far as the unit's cap allows.


static func create(ender_id: int) -> EndTurnCommand:
	var command := EndTurnCommand.new()
	command.unit_id = ender_id
	return command


func to_dict() -> Dictionary:
	return {"kind": "end_turn", "unit": unit_id}


func illegal_reason(state: BattleState) -> String:
	var unit: UnitState = state.unit(unit_id)
	if unit == null or not unit.is_alive():
		return "no such living unit"
	if state.active() != unit:
		return "not this unit's turn"
	return ""


func execute(state: BattleState, events: Array[BattleEvent]) -> void:
	Turns.end_turn(state, events)
