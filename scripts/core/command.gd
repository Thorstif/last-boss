class_name Command
extends RefCounted
## Base of everything that can change a battle. The player's taps and the hero AI produce
## the same commands, and Rules.apply is the only thing that runs them.
##
## A command validates and executes itself. Rules calls these two methods and never checks
## which kind of command it holds, so a new command needs no change to Rules.

var unit_id: int = -1


## Why this command is not allowed right now, or "" when it is.
func illegal_reason(_state: BattleState) -> String:
	return "unknown command"


## The command as plain data, for battle records (see Commands.from_dict).
func to_dict() -> Dictionary:
	return {"unit": unit_id}


## Changes `state` and appends what happened to `events`. Call it only through Rules.apply,
## which has already checked illegal_reason.
func execute(_state: BattleState, _events: Array[BattleEvent]) -> void:
	pass
