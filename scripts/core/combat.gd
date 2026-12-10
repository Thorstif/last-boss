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
	var applied := BattleEvent.make(BattleEvent.Kind.STATUS_APPLIED, target.id)
	applied.source_id = source_id
	applied.ref = status
	applied.amount = target.statuses[status]
	events.append(applied)
