class_name DeclareWindupCommand
extends Command
## Declare a wind-up: pay for it, mark its tiles, and end the turn. It resolves at the start of
## this unit's next turn against whatever stands on the marked tiles then.

var ability_id: StringName = &""
var target: Vector2i = Vector2i.ZERO


static func create(caster_id: int, ability: StringName, target_tile: Vector2i) -> DeclareWindupCommand:
	var command := DeclareWindupCommand.new()
	command.unit_id = caster_id
	command.ability_id = ability
	command.target = target_tile
	return command


func to_dict() -> Dictionary:
	return {"kind": "windup", "unit": unit_id, "ability": String(ability_id), "target": [target.x, target.y]}


func illegal_reason(state: BattleState) -> String:
	var unit: UnitState = state.unit(unit_id)
	if unit == null or not unit.is_alive():
		return "no such living unit"
	if state.active() != unit:
		return "not this unit's turn"
	var ability: AbilityDef = unit.ability(ability_id)
	if ability == null:
		return "unknown ability %s" % ability_id
	if not ability.is_windup:
		return "%s is not a wind-up" % ability_id
	if unit.has_windup():
		return "already has a wind-up declared"
	if unit.cooldowns.get(ability_id, 0) > 0:
		return "%s is on cooldown for %d more turns" % [ability_id, unit.cooldowns[ability_id]]
	if not unit.ap.can_afford(ability.ap_cost):
		return "not enough AP: %s costs %d" % [ability_id, ability.ap_cost]
	if not Targeting.is_valid(state, unit, ability, target):
		return "%s is not a valid target for %s" % [target, ability_id]
	return ""


func execute(state: BattleState, events: Array[BattleEvent]) -> void:
	var caster: UnitState = state.unit(unit_id)
	var ability: AbilityDef = caster.ability(ability_id)
	caster.ap.spend(ability.ap_cost)
	if ability.cooldown > 0:
		caster.cooldowns[ability_id] = ability.cooldown
	caster.windup_ability = ability_id
	caster.windup_target = target
	caster.windup_tiles = Targeting.area(state, caster, ability, target)
	var declared := BattleEvent.make(BattleEvent.Kind.WINDUP_DECLARED, caster.id)
	declared.ref = ability_id
	declared.tiles = caster.windup_tiles.duplicate()
	declared.amount = ability.ap_cost
	events.append(declared)
	Turns.end_turn(state, events)
