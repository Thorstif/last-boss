class_name BattleText
extends RefCounted
## The battle screen's longer texts, worked out from the state: the hero card, what a previewed
## cast would do, the Guild notice and the tavern's account of a run. Pure functions, so Battle
## stays about flow. Heroes go by name where they have one ("Brannoc the Knight"); mechanical
## lines (what a cast hits) keep to the class, which is what the player needs there.

## One line of the Guild's flavour per fight, in order.
## TODO(review): wording and tone are mine (the design's "wry villainy"); see DECISIONS_TO_REVIEW.md.
const NOTICE_LINES: Array[String] = [
	"Posted on the tavern door: slay the Evil Archmage, claim the hoard. Two applicants.",
	"The Guild notes that the last party is no longer accepting contracts.",
	"Hazard pay has been doubled. So, oddly, have the applicants.",
	"Reminder to members: the Evil Archmage is not a myth. Please stop asking.",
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
static func notice(number: int, count: int, party: Array[UnitState]) -> PackedStringArray:
	var title: String = "Fight %d of %d" % [number, count]
	if number == count:
		title += ": the finale"
	var lines: PackedStringArray = [NOTICE_LINES[(number - 1) % NOTICE_LINES.size()], ""]
	lines.append("The party:")
	for hero: UnitState in party:
		var name: String = hero_title(hero)
		if hero.legend_fight > 0:
			name += " (back: killed you last run)"
		elif hero.def.trait_name != "":
			name += " (veteran, %s)" % hero.def.trait_name
		lines.append("•  %s: %s" % [name, ROLE_LINES.get(hero.def.id, "")])
	return PackedStringArray([title, "\n".join(lines)])


## "Brannoc the Knight", or just "Knight" for a hero without a name.
static func hero_title(hero: UnitState) -> String:
	if hero.hero_name == "":
		return hero.def.display_name
	return "%s the %s" % [hero.hero_name, hero.def.display_name]


## The run's closing card: how it ended (with the Archmage's `quip`), the upgrades, the tavern's
## account, who hurt the boss most, and the seed and build.
static func run_summary(
		run: Run, log: RunLog, won: bool, fight: int, survivors: Array[Dictionary], quip: String) -> String:
	var lines: PackedStringArray = []
	if won:
		lines.append("Run won! All %d fights cleared.%s" % [run.encounter_count(), quip])
	else:
		lines.append("Defeated in fight %d of %d.%s" % [fight, run.encounter_count(), quip])
	var names: PackedStringArray = []
	for upgrade: UpgradeDef in run.upgrades:
		names.append(upgrade.display_name)
	lines.append("Upgrades: %s." % (", ".join(names) if not names.is_empty() else "none"))
	var tavern: PackedStringArray = tavern_account(
		run.run_def().lore, won, fight, log.fallen, survivors, run.run_seed)
	if not tavern.is_empty():
		lines.append("")
		lines.append_array(tavern)
		lines.append("")
	var deadliest: String = log.deadliest_class()
	if deadliest != "" and deadliest != "burning":
		lines.append("The %s hurt you most. Deal with it first next time." % deadliest.capitalize())
	lines.append("Seed %d, build %s." % [run.run_seed, log.version])
	return "\n".join(lines)


## The tavern's account of a finished run, a few lines: how it went, one of the fallen
## remembered, and after a loss, who is coming back. `survivors`: Run.survivors_of on a loss.
static func tavern_account(
		lore: LoreDef, won: bool, fight: int, fallen: Array[Dictionary], survivors: Array[Dictionary],
		run_seed: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	if lore == null:
		return lines
	if won:
		lines.append(lore.tavern_won % fallen.size())
	else:
		var killers: PackedStringArray = []
		for hero: Dictionary in survivors:
			killers.append("%s the %s" % [hero["name"], String(hero["class"]).capitalize()])
		lines.append(lore.tavern_lost % [fight, _and_list(killers) if not killers.is_empty() else "Nobody"])
	var remembered: Array[Dictionary] = fallen.filter(func(h: Dictionary) -> bool: return str(h.get("bio", "")) != "")
	if not remembered.is_empty():
		var hero: Dictionary = remembered[absi(run_seed) % remembered.size()]
		var who: String = "%s the %s" % [hero["name"], String(hero["class"]).capitalize()]
		lines.append(lore.tavern_fallen % [who, hero["bio"]])
	if not won:
		lines.append(lore.tavern_toll % fallen.size())
	return lines


## "A", "A and B", "A, B and C".
static func _and_list(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, -1)) + " and " + names[-1]


## The tapped hero's card: health, shield, statuses, wind-up and what the yellow tiles mean.
static func info_card(hero: UnitState) -> String:
	var title: String = hero_title(hero)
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
	var who: String = ""
	if hero.bio != "":
		who = " %s %s." % [hero.hero_name, hero.bio]
	return "%s.%s Yellow: where it can hit next turn." % [", ".join(parts), who]


## Who a previewed cast would hit, read from the rules' own preview of the command.
static func cast_summary(state: BattleState, caster_id: int, ability: AbilityDef, target: Vector2i) -> String:
	var preview: Array[BattleEvent] = Rules.preview(state, CastCommand.create(caster_id, ability.id, target))
	var hit: PackedStringArray = []
	var other: PackedStringArray = []
	for event: BattleEvent in preview:
		var who: String = state.unit(event.unit_id).def.display_name if event.unit_id >= 0 else ""
		match event.kind:
			BattleEvent.Kind.DAMAGE:
				if event.ref == Effects.SLAM:
					hit.append("%s -%d (slammed into %s)" % [who, event.amount, _obstacle(state, event.tiles[1])])
				else:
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


## What a pushed unit slammed into, said for the cast preview. Units are named as they stand
## before the cast.
static func _obstacle(state: BattleState, cell: Vector2i) -> String:
	if not state.board.in_bounds(cell) or state.board.tile_at(cell) == BoardDef.Tile.WALL:
		return "the wall"
	if state.board.tile_at(cell) == BoardDef.Tile.PILLAR:
		return "a pillar"
	var other: UnitState = state.unit_at(cell)
	return "the %s" % other.def.display_name if other != null else "another unit"


static func _teleports(ability: AbilityDef) -> bool:
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.TELEPORT:
			return true
	return false
