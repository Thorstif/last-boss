class_name BattleSetup
extends RefCounted
## Builds the starting BattleState. The full version will take a run and an encounter;
## for now it can only set up a lone boss on its throne.


## A battle with just the boss, placed on the throne and first in the turn order.
static func sandbox(board: BoardDef, boss_def: UnitDef) -> BattleState:
	var state := BattleState.new()
	state.board = board
	state.units.append(UnitState.new(0, boss_def, Team.BOSS, board.throne))
	state.turn_order.append(0)
	return state
