extends SceneTree
## Writes a golden replay: fight 1 of run seed 3 with the AI on both sides, its record, and the
## checksum of the final state. tests/unit/test_replay.gd replays it; when a rules change moves
## the checksum on purpose, run this again and commit the new file.
##
##   godot --headless -s tools/make_golden.gd

const OUT: String = "res://tests/replays/fight1_seed3.json"


func _initialize() -> void:
	var run_def: RunDef = load("res://data/runs/mvp_run.tres")
	var boss: UnitDef = AutoBattle.scripted_boss(load("res://data/units/archmage.tres"))
	var board: BoardDef = load("res://data/boards/boss_room.tres")
	var run := Run.new(run_def, boss, 3)
	var setup: Dictionary = run.to_dict()
	var state: BattleState = run.new_battle(board, boss)
	AutoBattle.play(state, run.stream("ai"))
	var golden: Dictionary = {
		"record": BattleRecord.capture("golden", setup, state).to_dict(),
		"checksum": state.checksum(),
		"winner": state.winner(),
		"rounds": state.round_number,
	}
	var file: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(golden, "\t"))
	print("wrote %s: %d commands, checksum %d" % [OUT, state.history.size(), golden["checksum"]])
	quit()
