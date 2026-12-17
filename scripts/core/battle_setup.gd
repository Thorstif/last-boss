class_name BattleSetup
extends RefCounted
## Builds the starting BattleState. The full version will take a run and an encounter;
## for now it places the boss on its throne and a party in a row near the entrance.


## A battle with just the boss, placed on the throne and first in the turn order.
static func sandbox(board: BoardDef, boss_def: UnitDef) -> BattleState:
	var state := BattleState.new()
	state.board = board
	state.units.append(UnitState.new(0, boss_def, Team.BOSS, board.throne))
	state.turn_order.append(0)
	return state


## The boss and a party. Heroes stand in a centred row three rows up from the bottom (clear of
## the door row, so the boss can still reach it), in the order given. Turn order is by
## initiative with ties broken by `rng`, but the fight opens on the boss's turn: heroes quicker
## than the boss take their first turn at the start of round 2, so between any two of the boss's
## turns each hero still acts once. The first turn is not begun.
## TODO(review): boss first in round 1 (the user's call; see DECISIONS_TO_REVIEW.md).
static func encounter(
		board: BoardDef, boss_def: UnitDef, hero_defs: Array[UnitDef],
		rng: RandomNumberGenerator) -> BattleState:
	var state := BattleState.new()
	state.board = board
	state.units.append(UnitState.new(0, boss_def, Team.BOSS, board.throne))
	var first_column: int = floori((board.width - hero_defs.size()) * 0.5)
	for index: int in hero_defs.size():
		var tile := Vector2i(first_column + index, board.height - 3)
		state.units.append(UnitState.new(index + 1, hero_defs[index], Team.HERO, tile))
	state.turn_order = Turns.build_order(state.units, rng)
	state.turn_index = state.turn_order.find(0)
	return state
