class_name BattleState
extends RefCounted
## Everything a command can change in one battle. The AI, previews and undo all rely on
## clone() being correct: definitions and the board are shared, everything else is copied.

## Shared. Copy its tiles into the state once tiles can change mid-battle.
var board: BoardDef
var units: Array[UnitState] = []
## Unit ids, fixed at setup. Dead units are skipped, not removed.
var turn_order: Array[int] = []
var turn_index: int = 0
var round_number: int = 1
## Ground effects by tile, such as burning ground.
var ground: Dictionary[Vector2i, GroundEffect] = {}
## Every command applied to this state, in order: with the setup, a full replay. Clones start
## empty, so the AI's look-ahead never pays to copy it.
var history: Array[Command] = []


## The unit with this id, or null.
func unit(id: int) -> UnitState:
	for candidate: UnitState in units:
		if candidate.id == id:
			return candidate
	return null


## The living unit standing on `tile`, or null when it is empty.
func unit_at(tile: Vector2i) -> UnitState:
	for candidate: UnitState in units:
		if candidate.is_alive() and candidate.pos == tile:
			return candidate
	return null


## The unit whose turn it is, or null if nobody is in the turn order.
func active() -> UnitState:
	if turn_order.is_empty():
		return null
	return unit(turn_order[turn_index])


func living(team: int) -> Array[UnitState]:
	var found: Array[UnitState] = []
	for candidate: UnitState in units:
		if candidate.team == team and candidate.is_alive():
			found.append(candidate)
	return found


## Tiles held by living units on the other side from `unit`. Nothing paths through these.
func enemy_cells(unit: UnitState) -> Dictionary:
	return _cells_where(unit, true)


## Tiles held by living units on `unit`'s side, not counting `unit` itself. Paths pass
## through these but cannot end on them.
func ally_cells(unit: UnitState) -> Dictionary:
	return _cells_where(unit, false)


## Team.HERO if the boss is dead, Team.BOSS once every hero that was in the battle is
## dead, else Team.NONE. A battle with no heroes in it has no winner yet.
func winner() -> int:
	var heroes: int = 0
	var living_heroes: int = 0
	for candidate: UnitState in units:
		if candidate.team == Team.BOSS and not candidate.is_alive():
			return Team.HERO
		if candidate.team == Team.HERO:
			heroes += 1
			if candidate.is_alive():
				living_heroes += 1
	if heroes > 0 and living_heroes == 0:
		return Team.BOSS
	return Team.NONE


func _cells_where(unit: UnitState, enemies: bool) -> Dictionary:
	var cells: Dictionary = {}
	for other: UnitState in units:
		if other == unit or not other.is_alive():
			continue
		if (other.team != unit.team) == enemies:
			cells[other.pos] = true
	return cells


## One number for the whole position: each unit's id, tile, health, shield and AP, in id order,
## plus the round. Two states that differ in any of those differ here (golden replays).
func checksum() -> int:
	var ordered: Array[UnitState] = units.duplicate()
	ordered.sort_custom(func(a: UnitState, b: UnitState) -> bool: return a.id < b.id)
	var sum: int = round_number
	for unit: UnitState in ordered:
		for value: int in [unit.id, unit.pos.x, unit.pos.y, unit.hp, unit.shield, unit.ap.current]:
			sum = (sum * 1_000_003 + value) % 2_147_483_647
	return sum


func clone() -> BattleState:
	var copy := BattleState.new()
	copy.board = board
	for source: UnitState in units:
		copy.units.append(source.clone())
	copy.turn_order = turn_order.duplicate()
	copy.turn_index = turn_index
	copy.round_number = round_number
	for tile: Vector2i in ground:
		copy.ground[tile] = ground[tile].clone()
	return copy
