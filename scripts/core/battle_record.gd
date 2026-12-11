class_name BattleRecord
extends RefCounted
## A whole battle as data: the run as it stood when the fight began, and every command applied,
## the player's and the AI's. With deterministic rules that replays the battle exactly (Replay).

var build: String = "dev"
## Run.to_dict() from the start of the fight: seed, encounter index, boss health, upgrades.
var setup: Dictionary = {}
var commands: Array[Command] = []


static func capture(build_version: String, run_setup: Dictionary, state: BattleState) -> BattleRecord:
	var record := BattleRecord.new()
	record.build = build_version
	record.setup = run_setup.duplicate(true)
	record.commands = state.history.duplicate()
	return record


func to_dict() -> Dictionary:
	var list: Array = []
	for command: Command in commands:
		list.append(command.to_dict())
	return {"build": build, "setup": setup, "commands": list}


## Null when the data is not a record. Commands this build does not know are reported by Replay
## as an outdated record, so they are kept as nulls here rather than dropped.
static func from_dict(data: Dictionary) -> BattleRecord:
	if not data.get("setup") is Dictionary or not data.get("commands") is Array:
		return null
	var record := BattleRecord.new()
	record.build = str(data.get("build", "dev"))
	record.setup = data["setup"]
	for entry: Variant in data["commands"]:
		record.commands.append(Commands.from_dict(entry) if entry is Dictionary else null)
	return record
