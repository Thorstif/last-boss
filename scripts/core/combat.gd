class_name Combat
extends RefCounted
## Shared outcomes of hits, so abilities and statuses report damage and deaths the same way.


## Resolve, the anti-stall rule: from round RESOLVE_ROUND every hero hit deals 1 more for each
## round past the one before it. Stalling always loses, so the boss has to commit.
## TODO(review): adopted the design's proposed Resolve rule as written; see DECISIONS_TO_REVIEW.md.
const RESOLVE_ROUND: int = 7


## Hurts `target` (its shield soaks damage first), reports it, and reports a death if that finished it.
static func damage(
		target: UnitState, amount: int, source_id: int, events: Array[BattleEvent]) -> void:
	if not target.is_alive() or amount <= 0:
		return
	if target.shield > 0:
		var absorbed: int = mini(target.shield, amount)
		set_shield(target, target.shield - absorbed, events)
		amount -= absorbed
		if amount <= 0:
			return
	target.hp = maxi(0, target.hp - amount)
	var hit := BattleEvent.make(BattleEvent.Kind.DAMAGE, target.id)
	hit.source_id = source_id
	hit.amount = amount
	hit.result = target.hp
	events.append(hit)
	if target.hp == 0:
		var died := BattleEvent.make(BattleEvent.Kind.UNIT_DIED, target.id)
		died.source_id = source_id
		events.append(died)


## Puts a status on `target`, or refreshes it to the longer of the two durations.
static func apply_status(
		target: UnitState, status: StringName, duration: int, source_id: int,
		events: Array[BattleEvent]) -> void:
	if not target.is_alive():
		return
	if target.immune.has(status):
		var resisted := BattleEvent.make(BattleEvent.Kind.STATUS_RESISTED, target.id)
		resisted.source_id = source_id
		resisted.ref = status
		events.append(resisted)
		return
	target.statuses[status] = maxi(duration, target.statuses.get(status, 0))
	if status == Status.TAUNTED:
		target.taunter = source_id
	var applied := BattleEvent.make(BattleEvent.Kind.STATUS_APPLIED, target.id)
	applied.source_id = source_id
	applied.ref = status
	applied.amount = target.statuses[status]
	events.append(applied)
	if status == Status.STUNNED:
		cancel_windup(target, events)


## Restores health up to the unit's maximum and reports what was actually restored.
static func heal(
		target: UnitState, amount: int, source_id: int, events: Array[BattleEvent]) -> void:
	if not target.is_alive():
		return
	var restored: int = mini(amount, target.def.max_hp - target.hp)
	if restored <= 0:
		return
	target.hp += restored
	var healed := BattleEvent.make(BattleEvent.Kind.HEAL, target.id)
	healed.source_id = source_id
	healed.amount = restored
	healed.result = target.hp
	events.append(healed)


## Throws away a declared wind-up (stunned or pushed) and reports it. Nothing if there is none.
static func cancel_windup(unit: UnitState, events: Array[BattleEvent]) -> void:
	if not unit.has_windup():
		return
	var cancelled := BattleEvent.make(BattleEvent.Kind.WINDUP_CANCELLED, unit.id)
	cancelled.ref = unit.windup_ability
	cancelled.tiles = unit.windup_tiles.duplicate()
	events.append(cancelled)
	unit.windup_ability = &""
	unit.windup_tiles = []


## Sets a unit's shield and reports the change.
static func set_shield(unit: UnitState, value: int, events: Array[BattleEvent]) -> void:
	if value == unit.shield:
		return
	var changed := BattleEvent.make(BattleEvent.Kind.SHIELD_CHANGED, unit.id)
	changed.amount = value - unit.shield
	changed.result = value
	events.append(changed)
	unit.shield = value


## Takes a status off a unit and reports it. Nothing if it does not have it.
static func remove_status(unit: UnitState, status: StringName, events: Array[BattleEvent]) -> void:
	if not unit.statuses.has(status):
		return
	unit.statuses.erase(status)
	if status == Status.TAUNTED:
		unit.taunter = -1
	var gone := BattleEvent.make(BattleEvent.Kind.STATUS_REMOVED, unit.id)
	gone.ref = status
	events.append(gone)


## Gives `unit` whatever ground effect lies on `tile`. Returns true if there was one.
static func touch_ground(
		state: BattleState, unit: UnitState, tile: Vector2i, events: Array[BattleEvent]) -> bool:
	if not state.ground.has(tile) or not unit.is_alive():
		return false
	var ground: GroundEffect = state.ground[tile]
	apply_status(unit, ground.status, ground.duration, ground.source_id, events)
	return true


## The bonus damage heroes deal this round (0 before Resolve starts).
static func resolve_bonus(state: BattleState) -> int:
	return maxi(0, state.round_number - (RESOLVE_ROUND - 1))
