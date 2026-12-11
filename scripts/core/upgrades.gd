class_name Upgrades
extends RefCounted
## Turns the boss's base data plus the upgrades taken into the data a battle uses. The base
## resources are shared and never changed: every upgraded ability and effect is a copy.

## An ability can hold at most this many modifiers. Passives are unlimited.
const SLOTS_PER_ABILITY: int = 2


## A copy of `base` with every upgrade's changes applied, in the order the upgrades were taken.
static func apply(base: UnitDef, upgrades: Array[UpgradeDef]) -> UnitDef:
	var def: UnitDef = base.duplicate()
	var copies: Array[AbilityDef] = []
	for ability: AbilityDef in base.abilities:
		copies.append(_copy_ability(ability))
	def.abilities = copies
	for upgrade: UpgradeDef in upgrades:
		for change: StatChange in upgrade.changes:
			_apply_change(def, change)
	return def


## Whether `upgrade` may still be taken given those already owned.
static func can_take(upgrade: UpgradeDef, owned: Array[UpgradeDef]) -> bool:
	if owned.has(upgrade):
		return false
	if upgrade.attaches_to == &"":
		return true
	return slots_used(upgrade.attaches_to, owned) < SLOTS_PER_ABILITY


static func slots_used(ability_id: StringName, owned: Array[UpgradeDef]) -> int:
	var used: int = 0
	for upgrade: UpgradeDef in owned:
		if upgrade.attaches_to == ability_id:
			used += 1
	return used


static func _copy_ability(source: AbilityDef) -> AbilityDef:
	var copy: AbilityDef = source.duplicate()
	var effects: Array[EffectDef] = []
	for effect: EffectDef in source.effects:
		effects.append(effect.duplicate())
	copy.effects = effects
	return copy


static func _apply_change(def: UnitDef, change: StatChange) -> void:
	match change.stat:
		StatChange.Stat.BOSS_AP_PER_TURN:
			def.ap_per_turn = maxi(0, def.ap_per_turn + change.amount)
		StatChange.Stat.BOSS_MAX_HP:
			def.max_hp = maxi(1, def.max_hp + change.amount)
		_:
			for ability: AbilityDef in def.abilities:
				if ability.id == change.ability_id:
					_change_ability(ability, change)


static func _change_ability(ability: AbilityDef, change: StatChange) -> void:
	match change.stat:
		StatChange.Stat.RADIUS:
			ability.radius = maxi(0, ability.radius + change.amount)
		StatChange.Stat.COOLDOWN:
			ability.cooldown = maxi(0, ability.cooldown + change.amount)
		StatChange.Stat.AP_COST:
			ability.ap_cost = maxi(1, ability.ap_cost + change.amount)
		StatChange.Stat.RANGE:
			ability.cast_range = maxi(0, ability.cast_range + change.amount)
		StatChange.Stat.DAMAGE:
			for effect: EffectDef in ability.effects:
				if effect.kind == EffectDef.Kind.DAMAGE:
					effect.amount = maxi(0, effect.amount + change.amount)
		StatChange.Stat.STATUS_DURATION:
			for effect: EffectDef in ability.effects:
				if effect.kind == EffectDef.Kind.APPLY_STATUS:
					effect.duration = maxi(1, effect.duration + change.amount)
