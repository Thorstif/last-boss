class_name UpgradePreview
extends RefCounted
## The before-and-after numbers an upgrade card shows ("Fireball radius 1 → 2"), worked out by
## applying the upgrades owned with and without the candidate and comparing the results. New
## behaviour (an extra effect, a chain) has no number to compare; the card's description covers it.

const ARROW: String = " → "


## One line per number the candidate changes, given what is already owned.
static func lines(base: UnitDef, owned: Array[UpgradeDef], candidate: UpgradeDef) -> PackedStringArray:
	var with_it: Array[UpgradeDef] = owned.duplicate()
	with_it.append(candidate)
	var before: UnitDef = Upgrades.apply(base, owned)
	var after: UnitDef = Upgrades.apply(base, with_it)
	var found: PackedStringArray = []
	_compare(found, "Health", before.max_hp, after.max_hp)
	_compare(found, "AP per turn", before.ap_per_turn, after.ap_per_turn)
	_compare(found, "Shield each turn", before.shield_per_turn, after.shield_per_turn)
	_compare(found, "AP per kill", before.ap_per_kill, after.ap_per_kill)
	for index: int in mini(before.abilities.size(), after.abilities.size()):
		_compare_ability(found, before.abilities[index], after.abilities[index])
	return found


static func _compare_ability(found: PackedStringArray, before: AbilityDef, after: AbilityDef) -> void:
	var name: String = after.display_name
	_compare(found, name + " AP", before.ap_cost, after.ap_cost)
	_compare(found, name + " cooldown", before.cooldown, after.cooldown)
	_compare(found, name + " range", before.cast_range, after.cast_range)
	_compare(found, name + " radius", before.radius, after.radius)
	if before.shape != after.shape:
		found.append("%s area: %s%s%s" % [
			name, _shape_name(before.shape), ARROW, _shape_name(after.shape)])
	_compare(found, name + " damage", _damage(before), _damage(after))
	_compare(found, name + " status turns", _status_turns(before), _status_turns(after))
	_compare(found, name + " blocked damage", _blocked(before), _blocked(after))
	var push_before: int = _push(before)
	var push_after: int = _push(after)
	if push_before != push_after:
		found.append("%s: %s%s%s" % [name, _push_text(push_before), ARROW, _push_text(push_after)])


static func _compare(found: PackedStringArray, label: String, before: int, after: int) -> void:
	if before != after:
		found.append("%s %d%s%d" % [label, before, ARROW, after])


## Unconditional direct damage (bonus damage against a status is new behaviour, not a number).
static func _damage(ability: AbilityDef) -> int:
	var total: int = 0
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.DAMAGE and effect.only_if_status == &"":
			total += effect.amount
	return total


static func _status_turns(ability: AbilityDef) -> int:
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.APPLY_STATUS:
			return effect.duration
	return 0


static func _blocked(ability: AbilityDef) -> int:
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.PUSH:
			return effect.blocked_damage
	return 0


static func _push(ability: AbilityDef) -> int:
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.PUSH:
			return effect.amount
	return 0


static func _push_text(amount: int) -> String:
	if amount < 0:
		return "pull %d" % -amount
	return "push %d" % amount


static func _shape_name(shape: AbilityDef.Shape) -> String:
	return String(AbilityDef.Shape.keys()[shape]).capitalize().to_lower()
