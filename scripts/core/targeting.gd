class_name Targeting
extends RefCounted
## Answers the two targeting questions for an ability: which targets are valid from here,
## and which tiles a chosen target affects. The UI uses the same answers the rules do.


static func is_valid(
		state: BattleState, caster: UnitState, ability: AbilityDef, target: Vector2i) -> bool:
	if ability.shape == AbilityDef.Shape.SELF:
		return target == caster.pos
	if ability.shape == AbilityDef.Shape.LINE:
		return lane(state, caster.pos, target, ability.cast_range).has(target)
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
		return not _taunted_away_from(state, caster, ability, occupant)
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
	if ability.shape == AbilityDef.Shape.LINE:
		for dir: Vector2i in Grid.DIRS:
			found.append_array(lane(state, caster.pos, caster.pos + dir, ability.cast_range))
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
	if ability.shape == AbilityDef.Shape.LINE:
		return lane(state, caster.pos, target, ability.cast_range)
	return Grid.square(state.board, target, ability.radius)


## The direction from `from` towards `to` if they lie on one of the 8 lines, else Vector2i.ZERO.
static func direction(from: Vector2i, to: Vector2i) -> Vector2i:
	var delta: Vector2i = to - from
	if delta == Vector2i.ZERO or not (delta.x == 0 or delta.y == 0 or absi(delta.x) == absi(delta.y)):
		return Vector2i.ZERO
	return delta.sign()


## The lane from `from` in the direction of `towards`: up to `length` tiles, ending before the
## first wall or pillar. Units do not stop it. Empty when `towards` is not on a line from `from`.
static func lane(
		state: BattleState, from: Vector2i, towards: Vector2i, length: int) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var dir: Vector2i = direction(from, towards)
	if dir == Vector2i.ZERO:
		return tiles
	var cell: Vector2i = from + dir
	while tiles.size() < length and state.board.in_bounds(cell) and not state.board.blocks_move(cell):
		tiles.append(cell)
		cell += dir
	return tiles


## A Taunted caster may only aim single-target abilities at whoever taunted it, while that unit
## lives and is itself a valid target. A taunter out of range or sight frees the caster, otherwise
## Taunt behind a pillar would lock the boss out of its own kit.
static func _taunted_away_from(
		state: BattleState, caster: UnitState, ability: AbilityDef, target: UnitState) -> bool:
	if not caster.statuses.has(Status.TAUNTED):
		return false
	var taunter: UnitState = state.unit(caster.taunter)
	if taunter == null or not taunter.is_alive() or taunter == target:
		return false
	if Grid.distance(caster.pos, taunter.pos) > ability.cast_range:
		return false
	return not ability.needs_sight or Grid.has_sight(state.board, caster.pos, taunter.pos)
