class_name Upgrades
extends RefCounted
## Turns a unit's base data plus the upgrades (or veteran traits) it has into the data a battle
## uses. The base resources are shared and never changed: every upgraded ability and effect is a
## copy. Order: extra effects and shape swaps first, then every add, then every multiply, then
## clamps, so the result never depends on the order upgrades were taken.

## An ability can hold at most this many modifiers. Passives are unlimited.
const SLOTS_PER_ABILITY: int = 2


## A copy of `base` with every upgrade applied.
static func apply(base: UnitDef, upgrades: Array[UpgradeDef]) -> UnitDef:
	var def: UnitDef = base.duplicate()
	var copies: Array[AbilityDef] = []
	for ability: AbilityDef in base.abilities:
		copies.append(_copy_ability(ability))
	def.abilities = copies
	for upgrade: UpgradeDef in upgrades:
		for ability: AbilityDef in def.abilities:
			if _attaches(upgrade, ability):
				for effect: EffectDef in upgrade.extra_effects:
					ability.effects.append(effect.duplicate())
				if upgrade.replace_shape:
					ability.shape = upgrade.new_shape
	for multiply: bool in [false, true]:
		for upgrade: UpgradeDef in upgrades:
			for change: StatChange in upgrade.changes:
				_apply_change(def, change, multiply)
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


static func _attaches(upgrade: UpgradeDef, ability: AbilityDef) -> bool:
	if upgrade.attaches_to != &"":
		return ability.id == upgrade.attaches_to
	return upgrade.attaches_to_tag != &"" and ability.tags.has(upgrade.attaches_to_tag)


static func _copy_ability(source: AbilityDef) -> AbilityDef:
	var copy: AbilityDef = source.duplicate()
	var effects: Array[EffectDef] = []
	for effect: EffectDef in source.effects:
		effects.append(effect.duplicate())
	copy.effects = effects
	return copy


## Adds (first pass) or multiplies (second pass) one stat, then clamps it.
static func _value(current: int, change: StatChange, multiply: bool) -> int:
	if multiply:
		return roundi(current * change.multiplier) if change.multiplier != 1.0 else current
	return current + change.amount


static func _apply_change(def: UnitDef, change: StatChange, multiply: bool) -> void:
	match change.stat:
		StatChange.Stat.BOSS_AP_PER_TURN:
			def.ap_per_turn = maxi(0, _value(def.ap_per_turn, change, multiply))
		StatChange.Stat.BOSS_MAX_HP:
			def.max_hp = maxi(1, _value(def.max_hp, change, multiply))
		StatChange.Stat.SHIELD_PER_TURN:
			def.shield_per_turn = maxi(0, _value(def.shield_per_turn, change, multiply))
		StatChange.Stat.AP_PER_KILL:
			def.ap_per_kill = maxi(0, _value(def.ap_per_kill, change, multiply))
		_:
			for ability: AbilityDef in def.abilities:
				if ability.id == change.ability_id:
					_change_ability(ability, change, multiply)


static func _change_ability(ability: AbilityDef, change: StatChange, multiply: bool) -> void:
	match change.stat:
		StatChange.Stat.RADIUS:
			ability.radius = maxi(0, _value(ability.radius, change, multiply))
		StatChange.Stat.COOLDOWN:
			ability.cooldown = maxi(0, _value(ability.cooldown, change, multiply))
		StatChange.Stat.AP_COST:
			ability.ap_cost = maxi(1, _value(ability.ap_cost, change, multiply))
		StatChange.Stat.RANGE:
			ability.cast_range = maxi(0, _value(ability.cast_range, change, multiply))
		_:
			for effect: EffectDef in ability.effects:
				_change_effect(effect, change, multiply)


static func _change_effect(effect: EffectDef, change: StatChange, multiply: bool) -> void:
	match change.stat:
		StatChange.Stat.DAMAGE:
			if effect.kind == EffectDef.Kind.DAMAGE and effect.only_if_status == &"":
				effect.amount = maxi(0, _value(effect.amount, change, multiply))
		StatChange.Stat.STATUS_DURATION:
			if effect.kind in [EffectDef.Kind.APPLY_STATUS, EffectDef.Kind.SPAWN_GROUND]:
				effect.duration = maxi(1, _value(effect.duration, change, multiply))
		StatChange.Stat.PUSH_DISTANCE:
			if effect.kind == EffectDef.Kind.PUSH:
				effect.amount = _value(effect.amount, change, multiply)
		StatChange.Stat.BLOCKED_DAMAGE:
			if effect.kind == EffectDef.Kind.PUSH:
				effect.blocked_damage = maxi(0, _value(effect.blocked_damage, change, multiply))
