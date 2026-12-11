extends SceneTree
## Headless balance simulator: the AI plays both sides (AutoBattle). Compare changes with it; it
## says nothing exact about how a person plays.
##
##   godot --headless -s tools/sim.gd                     # every party, 40 fights each
##   godot --headless -s tools/sim.gd -- --battles 200
##   godot --headless -s tools/sim.gd -- --runs 100       # whole runs with random picks
##   ... -- --runs 100 --boss-ap 7 --heal 0.4            # try a tuning change without editing data
##
## Per party: boss win rate, rounds, boss health lost, the round the first hero died, and how
## many wind-ups landed. Whole runs: clear rate and the boss's health entering each fight, next to
## the balance targets (par loss 12, 15, 22, 25, 30, 32).

const RUN_DEF: String = "res://data/runs/mvp_run.tres"
const BOSS: String = "res://data/units/archmage.tres"
const BOARD: String = "res://data/boards/boss_room.tres"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var battles: int = _arg(args, "--battles", 40)
	var runs: int = _arg(args, "--runs", 0)
	var run_def: RunDef = load(RUN_DEF)
	var boss: UnitDef = AutoBattle.scripted_boss(load(BOSS))
	var board: BoardDef = load(BOARD)
	# Overrides change the loaded copies in memory only; nothing is saved.
	boss.ap_per_turn = _arg(args, "--boss-ap", boss.ap_per_turn)
	run_def.heal_fraction = _float_arg(args, "--heal", run_def.heal_fraction)
	print("boss AP %d, heal %.0f%% between fights" % [boss.ap_per_turn, 100.0 * run_def.heal_fraction])
	if runs > 0:
		_simulate_runs(run_def, boss, board, runs)
	else:
		_simulate_parties(run_def, boss, board, battles)
	quit()


func _simulate_parties(run_def: RunDef, boss: UnitDef, board: BoardDef, battles: int) -> void:
	print("party            fight  boss wins  rounds  hp lost  1st death  wind-ups landed")
	for slot: int in run_def.slots.size():
		for party: PartyDef in run_def.slots[slot].compositions:
			var stats: Dictionary = {"wins": 0, "rounds": 0, "lost": 0, "death": 0, "deaths": 0,
				"declared": 0, "landed": 0}
			for n: int in battles:
				var run := Run.new(run_def, boss, n)
				run.index = slot
				var heroes: Array[UnitDef] = _party(party)
				var state: BattleState = run.new_battle(board, boss, heroes)
				var log := RunLog.new()
				log.begin_encounter(slot + 1, state)
				var events: Array[BattleEvent] = AutoBattle.play(state, Streams.make(n, "sim"))
				log.observe(state, events)
				log.end_encounter(state)
				var record: Dictionary = log.encounters[0]
				stats["wins"] += 1 if state.winner() == Team.BOSS else 0
				stats["rounds"] += state.round_number
				stats["lost"] += int(record["boss_hp_lost"])
				stats["declared"] += int(record["windups"]["declared"])
				stats["landed"] += int(record["windups"]["landed"])
				var death: int = _first_death_round(events)
				if death > 0:
					stats["death"] += death
					stats["deaths"] += 1
			print("%-16s %5d  %8.0f%%  %6.1f  %7.1f  %9s  %d/%d" % [
				_name(party), slot + 1, 100.0 * stats["wins"] / battles, float(stats["rounds"]) / battles,
				float(stats["lost"]) / battles,
				"%.1f" % (float(stats["death"]) / stats["deaths"]) if stats["deaths"] > 0 else "-",
				stats["landed"], stats["declared"]])


func _simulate_runs(run_def: RunDef, boss: UnitDef, board: BoardDef, runs: int) -> void:
	var cleared: int = 0
	var entering: Array[int] = []
	var reached: Array[int] = []
	for slot: int in run_def.slots.size():
		entering.append(0)
		reached.append(0)
	for n: int in runs:
		var run := Run.new(run_def, boss, 10_000 + n)
		var picks := Streams.make(n, "sim-picks")
		while true:
			entering[run.index] += run.boss_hp
			reached[run.index] += 1
			var state: BattleState = run.new_battle(board, boss)
			AutoBattle.play(state, run.stream("ai"))
			if state.winner() != Team.BOSS:
				break
			var outcome: Run.Outcome = run.record_result(state)
			if outcome == Run.Outcome.RUN_WON:
				cleared += 1
				break
			var offer: Array[UpgradeDef] = run.offer()
			if not offer.is_empty():
				run.take(offer[picks.randi_range(0, offer.size() - 1)])
	print("runs %d, cleared %.0f%%" % [runs, 100.0 * cleared / runs])
	print("fight  reached  boss hp entering (par 60, 60, 60, 56, 49, 37)")
	for slot: int in entering.size():
		var mean: String = "%.1f" % (float(entering[slot]) / reached[slot]) if reached[slot] > 0 else "-"
		print("%5d  %6.0f%%  %s" % [slot + 1, 100.0 * reached[slot] / runs, mean])


## The party's heroes with its veteran traits, as Run.veterans() would give them.
func _party(party: PartyDef) -> Array[UnitDef]:
	var heroes: Array[UnitDef] = []
	for slot: int in party.heroes.size():
		var hero: UnitDef = party.heroes[slot]
		if slot < party.traits.size() and party.traits[slot] != null:
			hero = Upgrades.apply(hero, [party.traits[slot]])
			hero.trait_name = party.traits[slot].display_name
		heroes.append(hero)
	return heroes


func _first_death_round(events: Array[BattleEvent]) -> int:
	var round_number: int = 1
	var boss_turns: int = 0
	for event: BattleEvent in events:
		if event.kind == BattleEvent.Kind.TURN_STARTED and event.unit_id == 0:
			boss_turns += 1
		if event.kind == BattleEvent.Kind.UNIT_DIED and event.unit_id != 0:
			return maxi(boss_turns, round_number)
	return 0


func _name(party: PartyDef) -> String:
	var letters: String = ""
	for hero: UnitDef in party.heroes:
		letters += hero.display_name.left(1)
	return letters + (" (vet)" if not party.traits.is_empty() else "")


func _arg(args: PackedStringArray, flag: String, default: int) -> int:
	var at: int = args.find(flag)
	return int(args[at + 1]) if at >= 0 and at + 1 < args.size() else default


func _float_arg(args: PackedStringArray, flag: String, default: float) -> float:
	var at: int = args.find(flag)
	return float(args[at + 1]) if at >= 0 and at + 1 < args.size() else default
