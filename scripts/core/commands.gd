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
