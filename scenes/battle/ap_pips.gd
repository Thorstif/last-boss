class_name ApPips
extends Control
## The boss's AP as a row of pips (the design's "AP pips"): filled for AP in hand, hollow for AP
## spent, and the pips a previewed move or spell would spend drawn in amber, so the cost reads
## before the second tap. Pips past the per-turn allowance (room for banked AP) have a gold rim.

const RADIUS: float = 12.0
const SPACING: float = 32.0
const FULL: Color = Color(0.72, 0.55, 1.0)
const FULL_CORE: Color = Color(0.92, 0.85, 1.0)
const SPENT: Color = Color(0.20, 0.17, 0.30)
const PREVIEW: Color = Color(1.0, 0.62, 0.22)
const BANK_RIM: Color = Color(1.0, 0.80, 0.36)
const RIM: Color = Color(0.36, 0.30, 0.52)

var _current: int = 0
var _maximum: int = 0
var _per_turn: int = 0
var _preview: int = 0


func set_ap(current: int, maximum: int, per_turn: int, preview_cost: int = 0) -> void:
	if [current, maximum, per_turn, preview_cost] == [_current, _maximum, _per_turn, _preview]:
		return
	_current = current
	_maximum = maximum
	_per_turn = per_turn
	_preview = clampi(preview_cost, 0, current)
	custom_minimum_size = Vector2(maxf(SPACING * maximum, SPACING), SPACING)
	queue_redraw()


func _draw() -> void:
	var middle: float = size.y * 0.5
	for index: int in _maximum:
		var centre := Vector2(SPACING * index + SPACING * 0.5, middle)
		var held: bool = index < _current
		var spending: bool = held and index >= _current - _preview
		if spending:
			draw_circle(centre, RADIUS, PREVIEW)
		elif held:
			draw_circle(centre, RADIUS, FULL)
			draw_circle(centre + Vector2(-3, -3), RADIUS * 0.4, FULL_CORE)
		else:
			draw_circle(centre, RADIUS, SPENT)
		var rim: Color = BANK_RIM if index >= _per_turn else RIM
		draw_arc(centre, RADIUS, 0.0, TAU, 32, rim, 2.5, true)
