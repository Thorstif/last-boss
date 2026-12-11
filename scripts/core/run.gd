class_name Run
extends RefCounted
## One run's progress: which encounter is next, which party was drawn for each slot, and the boss's
## health, which carries from fight to fight (with a share restored after each win). Pure rules.
## All randomness comes from named streams of the run seed (see Streams), so a seed fixes the
## whole run and a run resumed from a save rolls exactly what it would have. Heroes get names and
## bios from the lore the same way; legends (heroes who beat the last run) come back by name.

enum Outcome { CONTINUE, RUN_WON, RUN_LOST }

## How many upgrades each offer shows.
const OFFER_SIZE: int = 3
## Once two upgrades of a build are owned, its other upgrades are this many times as likely to be
## offered (the design's "1 in 3 becomes 1 in 2").
## TODO(review): x2 and the build each upgrade belongs to were my picks; see DECISIONS_TO_REVIEW.md.
const BUILD_WEIGHT: int = 2
## Names set aside per fight, so a staged party bigger than the drawn one never reuses a name.
const NAME_SEATS: int = 5

## Everything random in the run derives from this.
var run_seed: int = 0
## Which encounter is being fought, from 0.
var index: int = 0
## The boss's health going into the current encounter.
var boss_hp: int = 0
## Upgrades taken so far, in the order taken.
var upgrades: Array[UpgradeDef] = []
## Heroes who beat a past run, back for this one: {"name", "class", "fight"} each.
## TODO(review): legends are flavour only (no stat boost); see DECISIONS_TO_REVIEW.md.
var legends: Array[Dictionary] = []

var _def: RunDef
var _parties: Array[PartyDef] = []
## The lore's names and bios in this run's order (legends' names left out), dealt out in turn.
var _names: Array[String] = []
var _bios: Array[String] = []
## "encounter/slot" -> the legend that hero is.
var _legend_slots: Dictionary[String, Dictionary] = {}


## `past_legends`: heroes who beat a past run (anything but an Array of them is ignored).
func _init(run_def: RunDef, boss_def: UnitDef, seed_value: int, past_legends: Variant = []) -> void:
	_def = run_def
	run_seed = seed_value
	boss_hp = boss_def.max_hp
	for slot_index: int in run_def.slots.size():
		var slot: EncounterSlotDef = run_def.slots[slot_index]
		var rng: RandomNumberGenerator = Streams.make(run_seed, "party/%d" % slot_index)
		_parties.append(slot.compositions[rng.randi_range(0, slot.compositions.size() - 1)])
	for legend: Variant in past_legends if past_legends is Array else []:
		if legend is Dictionary and str(legend.get("name", "")) != "" and str(legend.get("class", "")) != "":
			legends.append({"name": str(legend["name"]), "class": str(legend["class"]),
				"fight": int(legend.get("fight", 1))})
	_deal_lore()


## What a save needs: ids and numbers only, never Resources. The parties are not stored; the
## seed draws them again exactly.
func to_dict() -> Dictionary:
	var taken: Array[String] = []
	for upgrade: UpgradeDef in upgrades:
		taken.append(String(upgrade.id))
	return {"seed": run_seed, "index": index, "boss_hp": boss_hp, "upgrades": taken, "legends": legends.duplicate(true)}


## A run rebuilt from to_dict(). Upgrade ids no longer in the pool are dropped. Null when the data
## does not describe a run this build can continue.
static func from_dict(data: Dictionary, run_def: RunDef, boss_def: UnitDef) -> Run:
	if not (data.get("seed") is float or data.get("seed") is int):
		return null
	var run := Run.new(run_def, boss_def, int(data["seed"]), data.get("legends", []))
	run.index = int(data.get("index", 0))
	if run.index < 0 or run.index >= run.encounter_count():
		return null
	run.boss_hp = int(data.get("boss_hp", boss_def.max_hp))
	for id: Variant in data.get("upgrades", []):
		for upgrade: UpgradeDef in run_def.upgrade_pool:
			if String(upgrade.id) == str(id):
				run.upgrades.append(upgrade)
	run.boss_hp = clampi(run.boss_hp, 1, run.boss_max_hp(boss_def))
	return run


## The stream `name` for the current encounter, e.g. stream("ai") is "ai/<index>".
func stream(name: String) -> RandomNumberGenerator:
	return Streams.make(run_seed, "%s/%d" % [name, index])


func run_def() -> RunDef:
	return _def


func encounter_count() -> int:
	return _parties.size()


func party() -> Array[UnitDef]:
	return _parties[index].heroes


## The current party with any veteran traits applied: a copy of each veteran's data carrying its
## trait, named on its card. Heroes without a trait are the shared definitions.
func veterans() -> Array[UnitDef]:
	var drawn: PartyDef = _parties[index]
	var heroes: Array[UnitDef] = []
	for slot: int in drawn.heroes.size():
		var hero: UnitDef = drawn.heroes[slot]
		var trait_def: UpgradeDef = drawn.traits[slot] if slot < drawn.traits.size() else null
		if trait_def != null:
			hero = Upgrades.apply(hero, [trait_def])
			hero.trait_name = trait_def.display_name
		heroes.append(hero)
	return heroes


## The battle for the current encounter: the drawn party (or `party_override`, for staging tests)
## against the boss at its carried-over health, with every upgrade taken applied to
## its data. The first turn is not begun.
func new_battle(
		board: BoardDef, boss_def: UnitDef, party_override: Array[UnitDef] = []) -> BattleState:
	var heroes: Array[UnitDef] = party_override if not party_override.is_empty() else veterans()
	var state: BattleState = BattleSetup.encounter(
		board, Upgrades.apply(boss_def, upgrades), heroes, stream("order"))
	state.unit(0).hp = boss_hp
	_name_heroes(state)
	return state


## Everyone a lost run should remember: the heroes standing at the end, as legends for the next.
static func survivors_of(state: BattleState, fight: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for unit: UnitState in state.living(Team.HERO):
		if unit.hero_name != "":
			found.append({"name": unit.hero_name, "class": String(unit.def.id), "fight": fight})
	return found


## Records a finished battle. A boss win carries its health forward, heals it, and moves to the
## next encounter (or ends the run if that was the last); a boss death ends the run.
func record_result(state: BattleState) -> Outcome:
	assert(state.winner() != Team.NONE, "the battle is not over")
	var boss: UnitState = state.unit(0)
	if not boss.is_alive():
		return Outcome.RUN_LOST
	index += 1
	if index >= _parties.size():
		return Outcome.RUN_WON
	var heal: int = ceili(boss.def.max_hp * _def.heal_fraction)
	boss_hp = mini(boss.def.max_hp, boss.hp + heal)
	return Outcome.CONTINUE


## Up to 3 upgrades to choose from, drawn from the pool with this encounter's "offers" stream:
## none already owned, none for an ability whose slots are full. Fewer (or none) are offered when
## the pool runs dry. Asking twice gives the same offer.
func offer() -> Array[UpgradeDef]:
	var rng: RandomNumberGenerator = stream("offers")
	var candidates: Array[UpgradeDef] = []
	for upgrade: UpgradeDef in _def.upgrade_pool:
		if Upgrades.can_take(upgrade, upgrades):
			candidates.append(upgrade)
	var offered: Array[UpgradeDef] = []
	while offered.size() < OFFER_SIZE and not candidates.is_empty():
		offered.append(candidates.pop_at(_weighted_pick(candidates, rng)))
	return offered


## Index of one candidate, drawn by weight: upgrades of a build already owned twice count double.
func _weighted_pick(candidates: Array[UpgradeDef], rng: RandomNumberGenerator) -> int:
	var weights: Array[int] = []
	var total: int = 0
	for upgrade: UpgradeDef in candidates:
		var weight: int = BUILD_WEIGHT if _owned_of_build(upgrade.build) >= 2 else 1
		weights.append(weight)
		total += weight
	var roll: int = rng.randi_range(0, total - 1)
	for pick: int in weights.size():
		roll -= weights[pick]
		if roll < 0:
			return pick
	return weights.size() - 1


func _owned_of_build(build: StringName) -> int:
	if build == &"":
		return 0
	var count: int = 0
	for upgrade: UpgradeDef in upgrades:
		if upgrade.build == build:
			count += 1
	return count


## Takes an upgrade. More maximum health also fills in that much of the carried-over health.
func take(upgrade: UpgradeDef) -> void:
	assert(Upgrades.can_take(upgrade, upgrades), "%s cannot be taken" % upgrade.id)
	upgrades.append(upgrade)
	for change: StatChange in upgrade.changes:
		if change.stat == StatChange.Stat.BOSS_MAX_HP:
			boss_hp = maxi(1, boss_hp + change.amount)


## The boss's maximum health with upgrades applied (what the HUD should show).
func boss_max_hp(boss_def: UnitDef) -> int:
	return Upgrades.apply(boss_def, upgrades).max_hp


## Shuffles the lore's names and bios with this run's "names" stream, and seats each legend on
## the first hero of its class in the run (one legend per hero).
func _deal_lore() -> void:
	var lore: LoreDef = _def.lore
	if lore == null:
		return
	var taken: Array[String] = []
	for legend: Dictionary in legends:
		taken.append(str(legend["name"]))
	var rng: RandomNumberGenerator = Streams.make(run_seed, "names")
	_names = _shuffled(lore.first_names.filter(func(n: String) -> bool: return not taken.has(n)), rng)
	_bios = _shuffled(lore.bios, rng)
	var waiting: Array[Dictionary] = legends.duplicate()
	for encounter: int in _parties.size():
		var heroes: Array[UnitDef] = _parties[encounter].heroes
		for slot: int in heroes.size():
			for legend: Dictionary in waiting:
				if legend["class"] == String(heroes[slot].id):
					_legend_slots["%d/%d" % [encounter, slot]] = legend
					waiting.erase(legend)
					break


## Names the current encounter's heroes: a legend where one is seated, otherwise the next name
## and bio in this run's order.
func _name_heroes(state: BattleState) -> void:
	if _def.lore == null or _names.is_empty() or _bios.is_empty():
		return
	var dealt: int = index * NAME_SEATS
	var slot: int = 0
	for unit: UnitState in state.units:
		if unit.team != Team.HERO:
			continue
		var legend: Dictionary = _legend_slots.get("%d/%d" % [index, slot], {})
		if not legend.is_empty() and legend["class"] == String(unit.def.id):
			unit.hero_name = legend["name"]
			unit.legend_fight = legend["fight"]
			unit.bio = _def.lore.legend_bio % unit.legend_fight
		else:
			unit.hero_name = _names[(dealt + slot) % _names.size()]
			unit.bio = _bios[(dealt + slot) % _bios.size()]
		slot += 1


static func _shuffled(items: Array, rng: RandomNumberGenerator) -> Array[String]:
	var order: Array[String] = []
	order.assign(items)
	for last: int in range(order.size() - 1, 0, -1):
		var pick: int = rng.randi_range(0, last)
		var held: String = order[last]
		order[last] = order[pick]
		order[pick] = held
	return order
