class_name Run
extends RefCounted
## One run's progress: which encounter is next, which party was drawn for each slot, and the boss's
## health, which carries from fight to fight (with a share restored after each win). Pure rules.
## All randomness is the rng passed in, drawn once per slot at the start, so a seed fixes the whole run.

enum Outcome { CONTINUE, RUN_WON, RUN_LOST }

## Which encounter is being fought, from 0.
var index: int = 0
## The boss's health going into the current encounter.
var boss_hp: int = 0

var _def: RunDef
var _parties: Array[PartyDef] = []


func _init(run_def: RunDef, boss_def: UnitDef, rng: RandomNumberGenerator) -> void:
	_def = run_def
	boss_hp = boss_def.max_hp
	for slot: EncounterSlotDef in run_def.slots:
		_parties.append(slot.compositions[rng.randi_range(0, slot.compositions.size() - 1)])


func encounter_count() -> int:
	return _parties.size()


func party() -> Array[UnitDef]:
	return _parties[index].heroes


## The battle for the current encounter: the drawn party (or `party_override`, for staging tests)
## against the boss at its carried-over health. The first turn is not begun.
func new_battle(
		board: BoardDef, boss_def: UnitDef, rng: RandomNumberGenerator,
		party_override: Array[UnitDef] = []) -> BattleState:
	var heroes: Array[UnitDef] = party_override if not party_override.is_empty() else party()
	var state: BattleState = BattleSetup.encounter(board, boss_def, heroes, rng)
	state.unit(0).hp = boss_hp
	return state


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
