class_name GroundEffect
extends RefCounted
## A status left on a tile (Lingering Flames: burning ground). It is given to a unit that starts
## its turn there or steps onto it, and counts down at the end of its source's turns.

var status: StringName = &""
## How long the status lasts on a unit it catches.
var duration: int = 1
## The source's turns left before the ground fades.
var turns_left: int = 1
var source_id: int = -1


func clone() -> GroundEffect:
	var copy := GroundEffect.new()
	copy.status = status
	copy.duration = duration
	copy.turns_left = turns_left
	copy.source_id = source_id
	return copy
