class_name Targeting
extends RefCounted
## Answers the two targeting questions for an ability: which targets are valid from here,
## and which tiles a chosen target affects. The UI uses the same answers the rules do.


static func is_valid(
		state: BattleState, caster: UnitState, ability: AbilityDef, target: Vector2i) -> bool:
	if ability.shape == AbilityDef.Shape.SELF:
		return target == caster.pos
	if not state.board.in_bounds(target) or state.board.blocks_move(target):
		return false
	var distance: int = Grid.distance(caster.pos, target)
	if distance > ability.cast_range:
		return false
	if ability.needs_sight and not Grid.has_sight(state.board, caster.pos, target):
		return false
	var occupant: UnitState = state.unit_at(target)
	if ability.shape == AbilityDef.Shape.UNIT:
		if occupant == null or occupant.team == caster.team:
			return false
		return not _taunted_away_from(state, caster, occupant)
	if ability.shape == AbilityDef.Shape.ALLY:
		return occupant != null and occupant.team == caster.team
	if ability.must_be_empty:
		return occupant == null
	return true


static func valid_targets(
		state: BattleState, caster: UnitState, ability: AbilityDef) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if ability.shape == AbilityDef.Shape.SELF:
		found.append(caster.pos)
		return found
	if ability.shape == AbilityDef.Shape.TILE:
		for cell: Vector2i in Grid.square(state.board, caster.pos, ability.cast_range):
			if is_valid(state, caster, ability, cell):
				found.append(cell)
		return found
	# UNIT and ALLY targets are always units, so look at the few units, not every tile in range.
	for unit: UnitState in state.units:
		if unit.is_alive() and is_valid(state, caster, ability, unit.pos):
			found.append(unit.pos)
	return found


## The tiles the ability would hit if aimed at `target`.
static func area(
		state: BattleState, caster: UnitState, ability: AbilityDef, target: Vector2i) -> Array[Vector2i]:
	if ability.shape == AbilityDef.Shape.SELF:
		return Grid.square(state.board, caster.pos, ability.radius)
	return Grid.square(state.board, target, ability.radius)


## A Taunted caster may only aim single-target abilities at whoever taunted it, while that unit lives.
static func _taunted_away_from(state: BattleState, caster: UnitState, target: UnitState) -> bool:
	if not caster.statuses.has(Status.TAUNTED):
		return false
	var taunter: UnitState = state.unit(caster.taunter)
	return taunter != null and taunter.is_alive() and taunter != target
