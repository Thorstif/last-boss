class_name AbilityText
extends RefCounted
## The long-press tooltip for an ability: its final numbers after upgrades, what it does, and
## which upgrades shape it.


static func describe(ability: AbilityDef, upgrades: Array[UpgradeDef]) -> String:
	var numbers: PackedStringArray = ["%d AP" % ability.ap_cost]
	if ability.cooldown > 0:
		numbers.append("cooldown %d" % ability.cooldown)
	if ability.shape != AbilityDef.Shape.SELF:
		numbers.append("range %d" % ability.cast_range)
	if ability.radius > 0:
		numbers.append("radius %d" % ability.radius)
	if ability.shape == AbilityDef.Shape.LINE:
		numbers.append("line")
	var does: PackedStringArray = []
	for effect: EffectDef in ability.effects:
		does.append(_effect(effect))
	var text: String = "%s: %s. %s." % [ability.display_name, ", ".join(numbers), ", ".join(does)]
	var shaping: PackedStringArray = []
	for upgrade: UpgradeDef in upgrades:
		if upgrade.attaches_to == ability.id \
				or (upgrade.attaches_to_tag != &"" and ability.tags.has(upgrade.attaches_to_tag)):
			shaping.append(upgrade.display_name)
	if not shaping.is_empty():
		text += " Upgrades: %s." % ", ".join(shaping)
	return text


static func _effect(effect: EffectDef) -> String:
	var condition: String = " to %s heroes" % String(effect.only_if_status).capitalize() \
		if effect.only_if_status != &"" else ""
	match effect.kind:
		EffectDef.Kind.DAMAGE:
			return "%d damage%s" % [effect.amount, condition]
		EffectDef.Kind.APPLY_STATUS:
			return "%s %d%s" % [String(effect.status).capitalize(), effect.duration, condition]
		EffectDef.Kind.HEAL:
			return "heals %d" % effect.amount
		EffectDef.Kind.TELEPORT:
			return "teleport"
		EffectDef.Kind.PUSH:
			var verb: String = "pull" if effect.amount < 0 else "push"
			return "%s %d (%d damage if slammed into a wall, pillar or unit)" % [
				verb, absi(effect.amount), effect.blocked_damage]
		EffectDef.Kind.REMOVE_STATUS:
			return "removes %s" % String(effect.status).capitalize()
		EffectDef.Kind.CHAIN:
			return "jumps to a hero within %d" % effect.reach
		EffectDef.Kind.BLAST_AT_ORIGIN:
			return "%d damage around where you left" % effect.amount
		EffectDef.Kind.SPAWN_GROUND:
			return "leaves %s ground for %d turns" % [String(effect.status).capitalize(), effect.lasts]
	return ""
