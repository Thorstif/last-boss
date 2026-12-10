class_name CastCommand
extends Command
## Use one of the unit's abilities on a target tile. SELF abilities aim at the caster's own tile.

var ability_id: StringName = &""
var target: Vector2i = Vector2i.ZERO


static func create(caster_id: int, ability: StringName, target_tile: Vector2i) -> CastCommand:
	var command := CastCommand.new()
	command.unit_id = caster_id
	command.ability_id = ability
	command.target = target_tile
	return command


func illegal_reason(state: BattleState) -> String:
	var unit: UnitState = state.unit(unit_id)
	if unit == null or not unit.is_alive():
		return "no such living unit"
	if state.active() != unit:
		return "not this unit's turn"
	var ability: AbilityDef = unit.ability(ability_id)
	if ability == null:
		return "unknown ability %s" % ability_id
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
	var hit_tiles: Array[Vector2i] = Targeting.area(state, caster, ability, target)
	caster.ap.spend(ability.ap_cost)
	if ability.cooldown > 0:
		caster.cooldowns[ability_id] = ability.cooldown
	var cast := BattleEvent.make(BattleEvent.Kind.ABILITY_CAST, caster.id)
	cast.ref = ability_id
	cast.tiles = hit_tiles
	cast.amount = ability.ap_cost
	events.append(cast)
	if ability.ap_cost > 0:
		var changed := BattleEvent.make(BattleEvent.Kind.AP_CHANGED, caster.id)
		changed.amount = -ability.ap_cost
		changed.result = caster.ap.current
		events.append(changed)
	var victims: Array[UnitState] = _units_in(state, caster, hit_tiles, false)
	var friends: Array[UnitState] = _units_in(state, caster, hit_tiles, true)
	for effect: EffectDef in ability.effects:
		match effect.kind:
			EffectDef.Kind.DAMAGE:
				for victim: UnitState in victims:
					Combat.damage(victim, effect.amount, caster.id, events)
			EffectDef.Kind.APPLY_STATUS:
				for victim: UnitState in victims:
					Combat.apply_status(victim, effect.status, effect.duration, caster.id, events)
			EffectDef.Kind.HEAL:
				for friend: UnitState in friends:
					Combat.heal(friend, effect.amount, caster.id, events)
			EffectDef.Kind.TELEPORT:
				var moved := BattleEvent.make(BattleEvent.Kind.UNIT_TELEPORTED, caster.id)
				moved.tiles = [caster.pos, target]
				events.append(moved)
				caster.pos = target


## Living units standing in `tiles`, in unit order: the caster's own side if `friendly`,
## otherwise the other side.
func _units_in(
		state: BattleState, caster: UnitState, tiles: Array[Vector2i],
		friendly: bool) -> Array[UnitState]:
	var found: Array[UnitState] = []
	for unit: UnitState in state.units:
		if unit.is_alive() and (unit.team == caster.team) == friendly and tiles.has(unit.pos):
			found.append(unit)
	return found
