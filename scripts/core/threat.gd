class_name Threat
extends RefCounted
## Where a unit could hit someone on its next turn: for each ability that deals damage or
## pushes there and then, and is ready by then, every tile it would hit from a tile the unit
## could walk to with the AP the ability leaves over. A line reaches along its lanes, an area
## spell adds its blast around each target, and range and sight count as they do for a real
## cast. Shown when the player taps a hero, which teaches ranges better than text.
##
## Left out: wind-ups (declared next turn, they land the turn after, and get their own striped
## warning when declared), abilities that only apply a status (Taunt), healing and self-only.


## TODO(review): what counts as a hit next turn; see DECISIONS_TO_REVIEW.md.
static func tiles(state: BattleState, unit_id: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var unit: UnitState = state.unit(unit_id)
	if unit == null or not unit.is_alive():
		return found
	var probe: BattleState = state.clone()
	var mover: UnitState = probe.unit(unit_id)
	var turn_ap: int = mini(mover.ap.per_turn + mover.ap.banked, mover.ap.maximum)
	mover.ap.current = turn_ap
	mover.ap.move_pool = 0
	var walks: Dictionary[Vector2i, int] = Rules.reachable_tiles(probe, unit_id)
	walks[unit.pos] = 0
	var marked: Dictionary[Vector2i, bool] = {}
	for ability: AbilityDef in unit.def.abilities:
		# Cooldowns tick down once at the start of its turn.
		if not _harmful(ability) or ability.ap_cost > turn_ap or unit.cooldowns.get(ability.id, 0) > 1:
			continue
		for from: Vector2i in walks:
			if walks[from] + ability.ap_cost <= turn_ap:
				for cell: Vector2i in _hits_from(state, from, ability):
					marked[cell] = true
	found.assign(marked.keys())
	return found


## Every tile `ability` could hit if cast from `from`.
static func _hits_from(state: BattleState, from: Vector2i, ability: AbilityDef) -> Array[Vector2i]:
	var hits: Array[Vector2i] = []
	if ability.shape == AbilityDef.Shape.LINE:
		for dir: Vector2i in Grid.DIRS:
			hits.append_array(Targeting.lane(state, from, from + dir, ability.cast_range))
		return hits
	for cell: Vector2i in Grid.square(state.board, from, ability.cast_range):
		if state.board.blocks_move(cell) or (ability.needs_sight and not Grid.has_sight(state.board, from, cell)):
			continue
		if ability.radius <= 0:
			if cell != from:  # the unit itself stands there: nobody else can be hit on it
				hits.append(cell)
			continue
		for blast: Vector2i in Grid.square(state.board, cell, ability.radius):
			if not state.board.blocks_move(blast):
				hits.append(blast)
	return hits


static func _harmful(ability: AbilityDef) -> bool:
	if ability.is_windup or ability.shape in [AbilityDef.Shape.SELF, AbilityDef.Shape.ALLY]:
		return false
	for effect: EffectDef in ability.effects:
		if effect.kind in [EffectDef.Kind.DAMAGE, EffectDef.Kind.PUSH, EffectDef.Kind.CHAIN]:
			return true
	return false
