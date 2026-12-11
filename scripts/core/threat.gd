class_name Threat
extends RefCounted
## Where a unit could hurt someone on its next turn: every tile in range (and sight, where the
## ability needs it) of a tile it could walk to with a full turn's AP. Shown when the player
## taps a hero, which teaches ranges better than text. Wind-ups count, though they land a turn
## later. Healing and self-only abilities do not.


## TODO(review): counts wind-up ranges although they land a turn later; see DECISIONS_TO_REVIEW.md.
static func tiles(state: BattleState, unit_id: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var unit: UnitState = state.unit(unit_id)
	if unit == null or not unit.is_alive():
		return found
	var probe: BattleState = state.clone()
	var mover: UnitState = probe.unit(unit_id)
	mover.ap.current = mini(mover.ap.per_turn + mover.ap.banked, mover.ap.maximum)
	mover.ap.move_pool = 0
	var stands: Array[Vector2i] = [unit.pos]
	for tile: Vector2i in Rules.reachable_tiles(probe, unit_id):
		if not stands.has(tile):
			stands.append(tile)
	var marked: Dictionary[Vector2i, bool] = {}
	for ability: AbilityDef in unit.def.abilities:
		if not _harmful(ability):
			continue
		for from: Vector2i in stands:
			for cell: Vector2i in Grid.square(state.board, from, ability.cast_range):
				if marked.has(cell) or state.board.blocks_move(cell):
					continue
				if not ability.needs_sight or Grid.has_sight(state.board, from, cell):
					marked[cell] = true
	found.assign(marked.keys())
	return found


static func _harmful(ability: AbilityDef) -> bool:
	if ability.shape in [AbilityDef.Shape.SELF, AbilityDef.Shape.ALLY]:
		return false
	for effect: EffectDef in ability.effects:
		if effect.kind in [EffectDef.Kind.DAMAGE, EffectDef.Kind.APPLY_STATUS, EffectDef.Kind.PUSH]:
			return true
	return false
