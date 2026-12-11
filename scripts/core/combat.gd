class_name Combat
extends RefCounted
## Shared outcomes of hits, so abilities and statuses report damage and deaths the same way.


## Hurts `target`, reports it, and reports a death if that finished it.
static func damage(
		target: UnitState, amount: int, source_id: int, events: Array[BattleEvent]) -> void:
	if not target.is_alive() or amount <= 0:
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
