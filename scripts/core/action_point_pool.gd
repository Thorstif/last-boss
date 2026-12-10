class_name ActionPointPool
extends RefCounted
## Example of the core-layer pattern: pure rules, no nodes, fully unit-testable.
## One unit's action points for a turn. Replace or grow it into the real AP system.

signal changed(current: int, maximum: int)

var maximum: int
var current: int


func _init(max_points: int = 6) -> void:
	maximum = max_points
	current = max_points


func can_afford(cost: int) -> bool:
	return cost >= 0 and cost <= current


## Returns false and changes nothing if the cost can't be paid.
func spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	current -= cost
	changed.emit(current, maximum)
	return true


func refill() -> void:
	current = maximum
	changed.emit(current, maximum)
