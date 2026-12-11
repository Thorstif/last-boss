class_name Replay
extends RefCounted
## Plays a BattleRecord back: rebuild the fight from its setup, begin it, apply each command.
## A command the rules now refuse means the rules changed under the record; that is reported in
## `error` (with the state as far as it got), never a crash.

var state: BattleState
var error: String = ""
## How many of the record's commands were applied.
var applied: int = 0


static func run(record: BattleRecord, run_def: RunDef, boss_def: UnitDef, board: BoardDef) -> Replay:
	var result := Replay.new()
	var run: Run = Run.from_dict(record.setup, run_def, boss_def)
	if run == null:
		result.error = "the record's setup does not describe a run"
		return result
	result.state = run.new_battle(board, boss_def)
	Rules.begin(result.state)
	for command: Command in record.commands:
		if command == null:
			result.error = "command %d is of a kind this build does not know" % result.applied
			return result
		var reason: String = Rules.illegal_reason(result.state, command)
		if reason != "":
			result.error = "command %d (%s) is now illegal: %s" % [result.applied, command.to_dict(), reason]
			return result
		Rules.apply(result.state, command)
		result.applied += 1
	return result
