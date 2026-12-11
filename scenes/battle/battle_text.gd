class_name BattleText
extends RefCounted
## The battle screen's longer texts, worked out from the state: the hero card, what a previewed
## cast would do, and the Guild notice. Pure functions, so Battle stays about flow.

## One line of the Guild's flavour per fight, in order.
## TODO(review): wording and tone are mine (the design's "wry villainy"); see DECISIONS_TO_REVIEW.md.
const NOTICE_LINES: Array[String] = [
	"Posted on the tavern door: slay the Archmage, claim the hoard. Two applicants.",
	"The Guild notes that the last party is no longer accepting contracts.",
	"Hazard pay has been doubled. So, oddly, have the applicants.",
	"Reminder to members: the Archmage is not a myth. Please stop asking.",
	"The Guild's insurers have asked to be removed from this mailing list.",
	"Veterans only. Previous applicants may not reapply, for obvious reasons.",
]
## What each hero class does, as the notice tells it.
const ROLE_LINES: Dictionary[StringName, String] = {
	&"knight": "Taunts you: single-target spells must aim at it. Tough.",
	&"ranger": "Shoots from long range. Break its line of sight with pillars.",
	&"cleric": "Heals the party. Kill it early or out-damage the healing.",
}


## The notice before fight `number` of `count`: [title, body].
static func notice(number: int, count: int, party: Array[UnitDef]) -> PackedStringArray:
	var title: String = "Fight %d of %d" % [number, count]
	if number == count:
		title += ": the finale"
	var lines: PackedStringArray = [NOTICE_LINES[(number - 1) % NOTICE_LINES.size()], ""]
	lines.append("The party:")
	for hero: UnitDef in party:
		var name: String = hero.display_name
		if hero.trait_name != "":
			name += " (veteran, %s)" % hero.trait_name
		lines.append("•  %s: %s" % [name, ROLE_LINES.get(hero.id, "")])
	return PackedStringArray([title, "\n".join(lines)])


## The tapped hero's card: health, shield, statuses, wind-up and what the yellow tiles mean.
static func info_card(hero: UnitState) -> String:
	var title: String = hero.def.display_name
	if hero.def.trait_name != "":
		title += " (%s)" % hero.def.trait_name
	var parts: PackedStringArray = ["%s %d/%d" % [title, hero.hp, hero.def.max_hp]]
	if hero.shield > 0:
		parts.append("shield %d" % hero.shield)
	for status: StringName in hero.statuses:
		parts.append("%s %d" % [String(status).capitalize(), hero.statuses[status]])
	if hero.has_windup():
		parts.append("winding up %s" % hero.ability(hero.windup_ability).display_name)
	for status: StringName in hero.immune:
		parts.append("immune to %s" % String(status).capitalize())
	return "%s. Yellow: where it can hit next turn." % ", ".join(parts)


## Who a previewed cast would hit, read from the rules' own preview of the command.
static func cast_summary(state: BattleState, caster_id: int, ability: AbilityDef, target: Vector2i) -> String:
	var preview: Array[BattleEvent] = Rules.preview(state, CastCommand.create(caster_id, ability.id, target))
	var hit: PackedStringArray = []
	var other: PackedStringArray = []
	for event: BattleEvent in preview:
		var who: String = state.unit(event.unit_id).def.display_name if event.unit_id >= 0 else ""
		match event.kind:
			BattleEvent.Kind.DAMAGE:
				hit.append("%s -%d" % [who, event.amount])
			BattleEvent.Kind.UNIT_PUSHED:
				other.append("%s moved %d" % [who, event.amount])
			BattleEvent.Kind.SHIELD_CHANGED:
				if event.amount < 0:
					hit.append("%s shield %d" % [who, event.amount])
			BattleEvent.Kind.STATUS_RESISTED:
				other.append("%s resists %s" % [who, String(event.ref).capitalize()])
			BattleEvent.Kind.AP_CHANGED:
				if event.amount > 0:
					other.append("+%d AP" % event.amount)
			BattleEvent.Kind.WINDUP_CANCELLED:
				other.append("%s's wind-up cancelled" % who)
	if hit.is_empty() and other.is_empty():
		return "No one is hit." if not ability.effects.is_empty() and not _teleports(ability) else ""
	var parts: PackedStringArray = []
	if not hit.is_empty():
		parts.append("Hits " + ", ".join(hit) + ".")
	if not other.is_empty():
		parts.append(", ".join(other) + ".")
	return " ".join(parts)


static func _teleports(ability: AbilityDef) -> bool:
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.TELEPORT:
			return true
	return false
