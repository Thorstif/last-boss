extends GutTest
## Battle records and replays: commands survive JSON, the AI is deterministic for a seed, a record
## replays to the same final state, an outdated record is reported rather than crashing, and the
## golden replay still lands on its checksum.

const GOLDEN: String = "res://tests/replays/fight1_seed3.json"

var _run_def: RunDef = load("res://data/runs/mvp_run.tres")
var _boss: UnitDef = AutoBattle.scripted_boss(load("res://data/units/archmage.tres"))
var _board: BoardDef = load("res://data/boards/boss_room.tres")


func _json(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))


func test_every_kind_of_command_survives_json() -> void:
	var path: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 2)]
	var originals: Array[Command] = [
		Commands.move(3, path), Commands.cast(0, &"fireball", Vector2i(4, 5)),
		Commands.end_turn(2), Commands.declare_windup(1, &"charge", Vector2i(0, 7)),
	]
	for original: Command in originals:
		var back: Command = Commands.from_dict(_json(original.to_dict()))
		assert_eq(back.to_dict(), original.to_dict())
	assert_null(Commands.from_dict({"kind": "dance", "unit": 1}))


func test_the_checksum_sees_health_position_and_ap() -> void:
	var state := TestBattles.from_text(["B..K"])
	var base: int = state.checksum()
	assert_eq(state.clone().checksum(), base, "a clone sums the same")
	var hurt := state.clone()
	hurt.unit(1).hp -= 1
	var moved := state.clone()
	moved.unit(1).pos = Vector2i(2, 0)
	var spent := state.clone()
	spent.unit(0).ap.current -= 1
	for changed: BattleState in [hurt, moved, spent]:
		assert_ne(changed.checksum(), base)


func test_a_seeded_ai_battle_plays_the_same_twice() -> void:
	var first: BattleState = _fight(5)
	var second: BattleState = _fight(5)
	assert_eq(_dicts(first.history), _dicts(second.history), "same commands: nothing used global randomness")
	assert_eq(first.checksum(), second.checksum())
	assert_ne(first.winner(), Team.NONE, "and the battle finished")


func test_a_record_replays_to_the_same_final_state() -> void:
	var run := Run.new(_run_def, _boss, 8)
	var setup: Dictionary = run.to_dict()
	var state: BattleState = run.new_battle(_board, _boss)
	AutoBattle.play(state, run.stream("ai"))
	var record: BattleRecord = BattleRecord.from_dict(_json(BattleRecord.capture("t", setup, state).to_dict()))
	var replay: Replay = Replay.run(record, _run_def, _boss, _board)
	assert_eq(replay.error, "")
	assert_eq(replay.applied, state.history.size())
	assert_eq(replay.state.checksum(), state.checksum())


func test_an_outdated_record_is_reported_not_crashed_on() -> void:
	var record := BattleRecord.new()
	record.setup = Run.new(_run_def, _boss, 8).to_dict()
	var into_the_wall: Array[Vector2i] = [Vector2i(0, 0)]
	record.commands = [Commands.move(0, into_the_wall)]
	var replay: Replay = Replay.run(record, _run_def, _boss, _board)
	assert_string_contains(replay.error, "now illegal")
	assert_eq(replay.applied, 0)
	var unknown: BattleRecord = BattleRecord.from_dict({"setup": record.setup, "commands": [{"kind": "dance"}]})
	assert_string_contains(Replay.run(unknown, _run_def, _boss, _board).error, "does not know")


func test_the_golden_replay_still_lands_on_its_checksum() -> void:
	var golden: Dictionary = _json(JSON.parse_string(FileAccess.get_file_as_string(GOLDEN)))
	var replay: Replay = Replay.run(BattleRecord.from_dict(golden["record"]), _run_def, _boss, _board)
	assert_eq(replay.error, "")
	assert_eq(replay.state.checksum(), int(golden["checksum"]),
		"a rules change moved this battle's outcome; if intended, run tools/make_golden.gd")
	assert_eq(replay.state.winner(), int(golden["winner"]))


func _fight(seed_value: int) -> BattleState:
	var run := Run.new(_run_def, _boss, seed_value)
	var state: BattleState = run.new_battle(_board, _boss)
	AutoBattle.play(state, run.stream("ai"))
	return state


func _dicts(commands: Array[Command]) -> Array:
	return commands.map(func(command: Command) -> Dictionary: return command.to_dict())
