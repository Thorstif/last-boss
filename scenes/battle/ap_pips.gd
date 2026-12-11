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

## Spent pips burst outward and fade; refilled pips pop in one after another.
const BURST_SECONDS: float = 0.3
const REFILL_STAGGER: float = 0.06
const REFILL_SECONDS: float = 0.22

var _current: int = 0
var _maximum: int = 0
var _per_turn: int = 0
var _preview: int = 0
## Pip index -> seconds into its animation; negative while waiting its turn (refills stagger).
var _spending: Dictionary[int, float] = {}
var _filling: Dictionary[int, float] = {}


func set_ap(current: int, maximum: int, per_turn: int, preview_cost: int = 0) -> void:
	if [current, maximum, per_turn, preview_cost] == [_current, _maximum, _per_turn, _preview]:
		return
	if maximum == _maximum and _maximum > 0:
		for index: int in range(current, _current):
			_spending[index] = 0.0
			_filling.erase(index)
		for index: int in range(_current, current):
			_filling[index] = -REFILL_STAGGER * (index - _current)
			_spending.erase(index)
	set_process(not _spending.is_empty() or not _filling.is_empty())
	_current = current
	_maximum = maximum
	_per_turn = per_turn
	_preview = clampi(preview_cost, 0, current)
	custom_minimum_size = Vector2(maxf(SPACING * maximum, SPACING), SPACING)
	queue_redraw()


## Pips animating right now (spent bursting, refills popping), for traces.
func animating() -> int:
	return _spending.size() + _filling.size()


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	for table: Dictionary[int, float] in [_spending, _filling]:
		var limit: float = BURST_SECONDS if table == _spending else REFILL_SECONDS
		for index: int in table.keys():
			table[index] += delta
			if table[index] >= limit:
				table.erase(index)
	queue_redraw()
	if _spending.is_empty() and _filling.is_empty():
		set_process(false)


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
		var grow: float = 1.0
		if _filling.has(index):
			var t: float = clampf(_filling[index] / REFILL_SECONDS, 0.0, 1.0)
			grow = 0.2 + 0.8 * t + 0.35 * sin(PI * t)  # pops past full size, then settles
			draw_circle(centre, RADIUS, SPENT)
			if t > 0.0:
				draw_circle(centre, RADIUS * grow, FULL)
		draw_arc(centre, RADIUS, 0.0, TAU, 32, rim, 2.5, true)
		if _spending.has(index):
			var t: float = clampf(_spending[index] / BURST_SECONDS, 0.0, 1.0)
			var ring: Color = Color(FULL, 1.0 - t)
			draw_arc(centre, RADIUS * (1.0 + 0.9 * t), 0.0, TAU, 32, ring, 3.0 * (1.0 - t) + 0.5, true)
