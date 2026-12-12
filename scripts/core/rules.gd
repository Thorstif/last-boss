class_name Rules
extends RefCounted
## The one entry point that changes a battle. Pure: `apply` changes the state it is given
## and nothing else. No signals, no nodes, no awaiting, no global random calls.
##
## The player's taps and the hero AI both go through here as commands, and the rules have
## finished before the first animation plays.


## Starts the first turn.
static func begin(state: BattleState) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	Turns.start_turn(state, events)
	return events


## Why a command is not allowed right now, or "" when it is. The UI and AI should never send
## an illegal command, so a reason is something to surface loudly, not to swallow.
static func illegal_reason(state: BattleState, command: Command) -> String:
	if state.winner() != Team.NONE:
		return "the battle is over"
	return command.illegal_reason(state)


static func legal(state: BattleState, command: Command) -> bool:
	return illegal_reason(state, command).is_empty()


## Runs a command against `state` and returns what happened, in order.
static func apply(state: BattleState, command: Command) -> Array[BattleEvent]:
	var reason: String = illegal_reason(state, command)
	assert(reason.is_empty(), "illegal command: %s" % reason)
	var events: Array[BattleEvent] = []
	if reason.is_empty():
		command.execute(state, events)
		state.history.append(command)
		if state.winner() != Team.NONE:
			var over := BattleEvent.make(BattleEvent.Kind.BATTLE_ENDED)
			over.result = state.winner()
			events.append(over)
	return events


## What a command would do, on a copy. The real state is untouched.
static func preview(state: BattleState, command: Command) -> Array[BattleEvent]:
	return apply(state.clone(), command)


## Every tile `unit_id` could end a move on right now, with the AP that walk would cost.
## Paths pass through allies but cannot end on them, and nothing paths through an enemy.
static func reachable_tiles(state: BattleState, unit_id: int) -> Dictionary[Vector2i, int]:
	var tiles: Dictionary[Vector2i, int] = {}
	var unit: UnitState = state.unit(unit_id)
	if unit == null or not unit.is_alive():
		return tiles
	var flood: FloodResult = movement_flood(state, unit)
	for tile: Vector2i in Grid.stoppable(flood, state.ally_cells(unit)):
		tiles[tile] = unit.move_cost(flood.cost[tile])
	return tiles


## The shortest path to `target`, or empty if the unit cannot stop there.
static func path_for(state: BattleState, unit_id: int, target: Vector2i) -> Array[Vector2i]:
	var unit: UnitState = state.unit(unit_id)
	if unit == null or not reachable_tiles(state, unit_id).has(target):
		return []
	return Grid.path_to(movement_flood(state, unit), target)


## The flood fill of everywhere `unit` could walk with the steps it has left: what is already in
## its move pool plus what its AP buys. Reach and paths both come from this one fill.
static func movement_flood(state: BattleState, unit: UnitState) -> FloodResult:
	@warning_ignore("integer_division")
	var budget: int = unit.ap.move_pool + unit.ap.current / unit.move_ap() * unit.move_rate()
	if unit.statuses.has(Status.ROOTED):
		budget = 0
	return Grid.flood(state.board, unit.pos, budget, state.enemy_cells(unit))
