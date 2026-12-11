class_name RunLog
extends RefCounted
## One JSON record per run for playtesters to paste back (the systems document's playtest log):
## build and seed, and per encounter the party, rounds, health lost, casts per spell, AP left
## unspent, wind-ups declared, landed and cancelled, and who hurt the boss. Also the upgrades
## offered and picked, and how the run ended. Fed with the same events the view animates. Also
## remembers every named hero who fell, for the tavern's account of the run.

var version: String = "dev"
var run_seed: int = 0
var encounters: Array[Dictionary] = []
var offers: Array[Dictionary] = []
var outcome: String = ""
## BattleRecord.to_dict() of the latest finished fight, so a tester's bug replays here.
var last_battle: Dictionary = {}
## Named heroes the boss has killed this run, in order: {"name", "class", "bio", "fight", "tile"}
## each, "tile" being [x, y] where they fell (their leavings lie there).
var fallen: Array[Dictionary] = []

## Wind-ups resolved but not yet seen to hit, by unit id.
var _resolving: Dictionary[int, bool] = {}


func _init(build_version: String = "dev", seed_value: int = 0) -> void:
	version = build_version
	run_seed = seed_value


## Opens the record for a new battle. Call once per encounter, before its events.
func begin_encounter(number: int, state: BattleState) -> void:
	# A run resumed mid-fight starts that fight again: replace its unfinished record.
	if not encounters.is_empty() and int(encounters[-1]["encounter"]) == number \
			and str(encounters[-1]["result"]) == "":
		encounters.pop_back()
	var party: Array[String] = []
	for unit: UnitState in state.units:
		if unit.team == Team.HERO:
			party.append(String(unit.def.id))
	encounters.append({
		"encounter": number, "party": party, "boss_hp_start": state.unit(0).hp,
		"rounds": 0, "boss_hp_lost": 0, "casts": {}, "ap_unspent": 0,
		"windups": {"declared": 0, "landed": 0, "cancelled": 0}, "damage_to_boss": {},
		"result": "",
	})
	_resolving.clear()


## Counts what a batch of events shows.
func observe(state: BattleState, events: Array[BattleEvent]) -> void:
	if encounters.is_empty():
		return
	var record: Dictionary = encounters[-1]
	var windups: Dictionary = record["windups"]
	for event: BattleEvent in events:
		match event.kind:
			BattleEvent.Kind.ABILITY_CAST:
				if event.unit_id == 0:
					var casts: Dictionary = record["casts"]
					casts[String(event.ref)] = int(casts.get(String(event.ref), 0)) + 1
			BattleEvent.Kind.WINDUP_DECLARED:
				windups["declared"] += 1
			BattleEvent.Kind.WINDUP_CANCELLED:
				windups["cancelled"] += 1
			BattleEvent.Kind.WINDUP_RESOLVED:
				_resolving[event.unit_id] = true
			BattleEvent.Kind.DAMAGE:
				if event.unit_id == 0:
					_hurt_boss(state, record, event)
			BattleEvent.Kind.TURN_ENDED:
				_resolving.erase(event.unit_id)
			BattleEvent.Kind.UNIT_DIED:
				_note_fallen(state.unit(event.unit_id), int(record["encounter"]))


## The boss ended its turn with `ap` left (before banking).
func note_end_turn(ap: int) -> void:
	if not encounters.is_empty():
		encounters[-1]["ap_unspent"] = int(encounters[-1]["ap_unspent"]) + ap


func end_encounter(state: BattleState) -> void:
	if encounters.is_empty():
		return
	var record: Dictionary = encounters[-1]
	record["rounds"] = state.round_number
	record["boss_hp_lost"] = int(record["boss_hp_start"]) - state.unit(0).hp
	record["result"] = "won" if state.winner() == Team.BOSS else "lost"


func note_offer(offered: Array[UpgradeDef], picked: UpgradeDef) -> void:
	var ids: Array[String] = []
	for upgrade: UpgradeDef in offered:
		ids.append(String(upgrade.id))
	offers.append({"offered": ids, "picked": String(picked.id) if picked != null else ""})


## The hero class that dealt the boss the most damage this run, or "" if none did.
func deadliest_class() -> String:
	var totals: Dictionary[String, int] = {}
	for record: Dictionary in encounters:
		var damage: Dictionary = record["damage_to_boss"]
		for who: String in damage:
			totals[who] = totals.get(who, 0) + int(damage[who])
	var best: String = ""
	for who: String in totals:
		if best == "" or totals[who] > totals[best]:
			best = who
	return best


func to_dict() -> Dictionary:
	return {
		"version": version, "seed": run_seed, "encounters": encounters, "offers": offers,
		"outcome": outcome, "last_battle": last_battle, "fallen": fallen,
	}


static func from_dict(data: Dictionary) -> RunLog:
	var log := RunLog.new(str(data.get("version", "dev")), int(data.get("seed", 0)))
	for record: Variant in data.get("encounters", []):
		if record is Dictionary:
			log.encounters.append(record)
	for offer: Variant in data.get("offers", []):
		if offer is Dictionary:
			log.offers.append(offer)
	for hero: Variant in data.get("fallen", []):
		if hero is Dictionary:
			log.fallen.append(hero)
	log.outcome = str(data.get("outcome", ""))
	var battle: Variant = data.get("last_battle", {})
	log.last_battle = battle if battle is Dictionary else {}
	return log


func _note_fallen(unit: UnitState, fight: int) -> void:
	if unit.team == Team.HERO and unit.hero_name != "":
		fallen.append({"name": unit.hero_name, "class": String(unit.def.id), "bio": unit.bio, "fight": fight,
			"tile": [unit.pos.x, unit.pos.y]})


func _hurt_boss(state: BattleState, record: Dictionary, event: BattleEvent) -> void:
	var source: UnitState = state.unit(event.source_id) if event.source_id >= 0 else null
	var who: String = String(source.def.id) if source != null else "burning"
	var damage: Dictionary = record["damage_to_boss"]
	damage[who] = int(damage.get(who, 0)) + event.amount
	if source != null and _resolving.has(source.id):
		_resolving.erase(source.id)
		record["windups"]["landed"] += 1
