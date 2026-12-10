class_name FloodResult
extends RefCounted
## Output of Grid.flood: every tile reachable within the step budget.

var start: Vector2i = Vector2i.ZERO
## Steps needed to reach each tile. Includes the start tile at 0.
var cost: Dictionary[Vector2i, int] = {}
## The tile each reached tile was entered from. The start tile has no entry.
var came_from: Dictionary[Vector2i, Vector2i] = {}


func can_reach(cell: Vector2i) -> bool:
	return cost.has(cell)
