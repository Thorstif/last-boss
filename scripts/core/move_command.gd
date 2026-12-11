class_name MoveCommand
extends Command
## Walk a unit along a path, one adjacent tile per step.

## The tiles to walk through, in order. Excludes the tile the unit starts on.
var path: Array[Vector2i] = []


static func create(mover_id: int, steps: Array[Vector2i]) -> MoveCommand:
	var command := MoveCommand.new()
	command.unit_id = mover_id
	command.path = steps
	return command


func to_dict() -> Dictionary:
	var steps: Array = []
	for step: Vector2i in path:
		steps.append([step.x, step.y])
	return {"kind": "move", "unit": unit_id, "path": steps}


func illegal_reason(state: BattleState) -> String:
	var unit: UnitState = state.unit(unit_id)
	if unit == null or not unit.is_alive():
		return "no such living unit"
	if state.active() != unit:
		return "not this unit's turn"
	if unit.statuses.has(Status.ROOTED):
		return "rooted units cannot move"
	if path.is_empty():
		return "the path is empty"
	var enemies: Dictionary = state.enemy_cells(unit)
	var from: Vector2i = unit.pos
	for step: Vector2i in path:
		var dir: Vector2i = step - from
		if not Grid.DIRS.has(dir):
			return "%s is not next to %s" % [step, from]
		if not Grid.can_step(state.board, from, dir, enemies):
			return "cannot step from %s to %s" % [from, step]
		from = step
	if from == unit.pos:
		return "the path ends where it starts"
	if state.unit_at(from) != null:
		return "%s is occupied" % from
	var cost: int = unit.ap.move_cost(path.size(), unit.move_rate())
	if cost < 0 or not unit.ap.can_afford(cost):
		return "not enough AP: %d steps need %d AP" % [path.size(), cost]
	return ""


func execute(state: BattleState, events: Array[BattleEvent]) -> void:
	var unit: UnitState = state.unit(unit_id)
	var ap_before: int = unit.ap.current
	unit.ap.spend_move(path.size(), unit.move_rate())
	unit.pos = path[path.size() - 1]
	var spent: int = ap_before - unit.ap.current
	var moved := BattleEvent.make(BattleEvent.Kind.UNIT_MOVED, unit.id)
	moved.tiles = path.duplicate()
	moved.amount = spent
	moved.result = unit.ap.current
	events.append(moved)
	if spent > 0:
		var changed := BattleEvent.make(BattleEvent.Kind.AP_CHANGED, unit.id)
		changed.amount = -spent
		changed.result = unit.ap.current
		events.append(changed)
	for step: Vector2i in path:
		if Combat.touch_ground(state, unit, step, events):
			break  # one dose per walk
