class_name Turns
extends RefCounted
## Turn flow: who acts when. Individual turns in initiative order, fixed for the encounter.
## Static and pure, like Rules.


## Unit ids sorted by initiative, highest first. Ties are broken by a seeded roll: one roll
## per unit, drawn in unit order, so the same seed always gives the same order.
static func build_order(units: Array[UnitState], rng: RandomNumberGenerator) -> Array[int]:
	var keyed: Array[Array] = []
	for unit: UnitState in units:
		keyed.append([unit.def.initiative, rng.randi(), unit.id])
	keyed.sort_custom(_before)
	var order: Array[int] = []
	for entry: Array in keyed:
		order.append(entry[2])
	return order


## Starts the active unit's turn: it gains its AP allowance plus whatever it banked, its
## cooldowns tick down, its shield is restored, ground under it takes hold, Burning hurts it and
## a declared wind-up resolves. A unit that burns to death loses the turn.
static func start_turn(state: BattleState, events: Array[BattleEvent]) -> void:
	var unit: UnitState = state.active()
	if unit == null:
		return
	unit.ap.start_turn()
	for ability_id: StringName in unit.cooldowns.keys():
		unit.cooldowns[ability_id] -= 1
		if unit.cooldowns[ability_id] <= 0:
			unit.cooldowns.erase(ability_id)
	var started := BattleEvent.make(BattleEvent.Kind.TURN_STARTED, unit.id)
	started.amount = state.round_number
	started.result = unit.ap.current
	events.append(started)
	if unit.def.shield_per_turn > unit.shield:
		Combat.set_shield(unit, unit.def.shield_per_turn, events)
	Combat.touch_ground(state, unit, unit.pos, events)
	if unit.statuses.has(Status.BURNING):
		Combat.damage(unit, Status.BURN_DAMAGE, -1, events)
	if unit.is_alive() and unit.has_windup():
		_resolve_windup(state, unit, events)
	if state.winner() != Team.NONE:
		return
	if not unit.is_alive() or unit.statuses.has(Status.STUNNED):
		end_turn(state, events)


## Ends the active unit's turn (unspent AP is banked up to its cap, statuses lose a turn) and
## starts the next living unit's. Passing the last unit in the order begins a new round.
static func end_turn(state: BattleState, events: Array[BattleEvent]) -> void:
	var ending: UnitState = state.active()
	if ending == null:
		return
	ending.ap.end_turn()
	for status: StringName in ending.immune.keys():
		ending.immune[status] -= 1
		if ending.immune[status] <= 0:
			ending.immune.erase(status)
	for status: StringName in ending.statuses.keys():
		ending.statuses[status] -= 1
		if ending.statuses[status] <= 0:
			ending.statuses.erase(status)
			if status == Status.TAUNTED:
				ending.taunter = -1
			if Status.CONTROL.has(status):
				ending.immune[status] = 1  # through this unit's next turn
			var gone := BattleEvent.make(BattleEvent.Kind.STATUS_REMOVED, ending.id)
			gone.ref = status
			events.append(gone)
	_fade_ground(state, ending, events)
	var ended := BattleEvent.make(BattleEvent.Kind.TURN_ENDED, ending.id)
	ended.amount = state.round_number
	ended.result = ending.ap.banked
	events.append(ended)
	var count: int = state.turn_order.size()
	for _step: int in count:
		state.turn_index += 1
		if state.turn_index >= count:
			state.turn_index = 0
			state.round_number += 1
		if state.active().is_alive():
			break
	start_turn(state, events)


## Fires the unit's declared wind-up at the tiles it marked, then clears it.
static func _resolve_windup(state: BattleState, unit: UnitState, events: Array[BattleEvent]) -> void:
	var ability: AbilityDef = unit.ability(unit.windup_ability)
	var tiles: Array[Vector2i] = unit.windup_tiles.duplicate()
	var target: Vector2i = unit.windup_target
	unit.windup_ability = &""
	unit.windup_tiles = []
	var resolved := BattleEvent.make(BattleEvent.Kind.WINDUP_RESOLVED, unit.id)
	resolved.ref = ability.id
	resolved.tiles = tiles
	events.append(resolved)
	Effects.apply(state, unit, ability, target, tiles, events)


## Ground left by `source` loses one of its turns; spent ground is removed.
static func _fade_ground(state: BattleState, source: UnitState, events: Array[BattleEvent]) -> void:
	for tile: Vector2i in state.ground.keys():
		var ground: GroundEffect = state.ground[tile]
		if ground.source_id != source.id:
			continue
		ground.turns_left -= 1
		if ground.turns_left <= 0:
			state.ground.erase(tile)
			var gone := BattleEvent.make(BattleEvent.Kind.GROUND_REMOVED, source.id)
			gone.tiles = [tile]
			gone.ref = ground.status
			events.append(gone)


static func _before(a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] > b[0]
	if a[1] != b[1]:
		return a[1] > b[1]
	return a[2] < b[2]
