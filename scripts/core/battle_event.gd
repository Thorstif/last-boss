class_name BattleEvent
extends RefCounted
## What happened, in order. One flat class: a kind plus a few general fields keeps the
## presenter to a single match. Events carry results (health or AP after the change),
## because by the time one plays the state has already moved on.

enum Kind {
	TURN_STARTED, TURN_ENDED, UNIT_MOVED, ABILITY_CAST,
	DAMAGE, HEAL, STATUS_APPLIED, STATUS_REMOVED,
	UNIT_PUSHED, UNIT_TELEPORTED, UNIT_DIED,
	WINDUP_DECLARED, WINDUP_CANCELLED,
	GROUND_ADDED, GROUND_REMOVED, AP_CHANGED, BATTLE_ENDED,
	SHIELD_CHANGED, WINDUP_RESOLVED, STATUS_RESISTED,
}

var kind: Kind = Kind.TURN_STARTED
## Who it happened to, and who caused it.
var unit_id: int = -1
var source_id: int = -1
var tiles: Array[Vector2i] = []
var amount: int = 0
## Health or AP after the change.
var result: int = 0
## Ability or status id.
var ref: StringName = &""
## Events sharing a group play together.
var group: int = 0


static func make(event_kind: Kind, for_unit: int = -1) -> BattleEvent:
	var event := BattleEvent.new()
	event.kind = event_kind
	event.unit_id = for_unit
	return event
