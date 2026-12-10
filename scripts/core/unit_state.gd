class_name UnitState
extends RefCounted
## One unit's state inside one battle. Outside the state a unit is always its integer id:
## a UnitState reference is only valid for the BattleState it came from.

var id: int = -1
## Shared with every other state, never modified.
var def: UnitDef
var team: int = Team.NONE
var pos: Vector2i = Vector2i.ZERO
var hp: int = 0
var ap: ActionPointPool


func _init(
		unit_id: int = -1, unit_def: UnitDef = null,
		unit_team: int = Team.NONE, tile: Vector2i = Vector2i.ZERO) -> void:
	id = unit_id
	def = unit_def
	team = unit_team
	pos = tile
	if unit_def != null:
		hp = unit_def.max_hp
		ap = ActionPointPool.new(unit_def.ap_per_turn, unit_def.ap_bank_max)


func is_alive() -> bool:
	return hp > 0


## Tiles per AP. Statuses such as Chilled will change this; everything reads it here.
func move_rate() -> int:
	return def.move_rate


## Copies everything that can change; shares the definition.
func clone() -> UnitState:
	var copy := UnitState.new(id, def, team, pos)
	copy.hp = hp
	copy.ap = ap.clone()
	return copy
