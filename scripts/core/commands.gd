class_name Commands
extends RefCounted
## Builds commands by name. Code that plans or issues many kinds of command (the hero AI)
## uses these so it needs only the Command base type, not every subclass.


static func move(unit_id: int, path: Array[Vector2i]) -> Command:
	return MoveCommand.create(unit_id, path)


static func cast(unit_id: int, ability_id: StringName, target: Vector2i) -> Command:
	return CastCommand.create(unit_id, ability_id, target)


static func end_turn(unit_id: int) -> Command:
	return EndTurnCommand.create(unit_id)


static func declare_windup(unit_id: int, ability_id: StringName, target: Vector2i) -> Command:
	return DeclareWindupCommand.create(unit_id, ability_id, target)


## A command rebuilt from Command.to_dict() (after a trip through JSON), or null if the data is
## not a command this build knows.
static func from_dict(data: Dictionary) -> Command:
	var unit_id: int = int(data.get("unit", -1))
	match str(data.get("kind", "")):
		"move":
			var path: Array[Vector2i] = []
			for step: Variant in data.get("path", []):
				path.append(_tile(step))
			return move(unit_id, path)
		"cast":
			return cast(unit_id, StringName(str(data.get("ability", ""))), _tile(data.get("target")))
		"end_turn":
			return end_turn(unit_id)
		"windup":
			return declare_windup(unit_id, StringName(str(data.get("ability", ""))), _tile(data.get("target")))
	return null


static func _tile(value: Variant) -> Vector2i:
	if value is Array and (value as Array).size() == 2:
		return Vector2i(int(value[0]), int(value[1]))
	return Vector2i(-1, -1)
