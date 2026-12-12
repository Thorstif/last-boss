class_name ActionPointPool
extends RefCounted
## One unit's action points across turns. Pure rules: no nodes, fully unit-testable.
##
## Per turn a unit gains `per_turn` AP. Unused AP carry over up to `bank_max` (the boss
## banks 2, heroes bank 0), so a pool never holds more than `maximum = per_turn + bank_max`.
## Moving is paid in AP too: `group_ap` AP (normally 1) fills a "move pool" with `move_rate`
## steps, and steps left in the pool last until the end of the turn. At a move rate of 1 every
## step simply costs `group_ap` AP and the pool stays empty.
##
## The numbers are arguments, not constants: they belong in unit data, not in code.

signal changed(current: int, maximum: int)

var per_turn: int
var bank_max: int
var current: int
## AP carried over from the last turn. Consumed by start_turn().
var banked: int = 0
## Steps already paid for and not yet walked.
var move_pool: int = 0

## The most AP a pool can ever hold: a full turn's allowance plus a full bank.
var maximum: int:
	get:
		return per_turn + bank_max


## A fresh pool starts with its first turn's allowance and nothing banked.
func _init(turn_allowance: int = 6, bank_limit: int = 0) -> void:
	per_turn = turn_allowance
	bank_max = bank_limit
	current = turn_allowance


## An independent copy: same numbers, none of the signal connections. Battle states are
## cloned for AI, previews and undo, and a clone must never drive the real HUD.
func clone() -> ActionPointPool:
	var copy := ActionPointPool.new(per_turn, bank_max)
	copy.current = current
	copy.banked = banked
	copy.move_pool = move_pool
	return copy


func can_afford(cost: int) -> bool:
	return cost >= 0 and cost <= current


## Returns false and changes nothing if the cost can't be paid.
func spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	current -= cost
	changed.emit(current, maximum)
	return true


## Turn start: gain the allowance plus whatever was banked, capped at `maximum`.
## The bank is emptied and any unwalked steps from last turn are gone.
func start_turn() -> void:
	current = mini(per_turn + banked, maximum)
	banked = 0
	move_pool = 0
	changed.emit(current, maximum)


## Turn end: carry unused AP over, up to the bank limit. The rest is lost.
func end_turn() -> void:
	banked = mini(current, bank_max)


## How many AP would be thrown away if the turn ended now. Drives the "End Turn with
## AP left" warning.
func wasted_if_ended() -> int:
	return maxi(0, current - bank_max)


## Gains AP mid-turn (Soul Siphon), never past the cap. Returns how much was actually gained.
func gain(amount: int) -> int:
	var before: int = current
	current = mini(current + amount, maximum)
	changed.emit(current, maximum)
	return current - before


## Top up to the cap. For tests and debug tools; play uses start_turn().
func refill() -> void:
	current = maximum
	changed.emit(current, maximum)


## AP needed to walk `steps` tiles at `move_rate` tiles per `group_ap` AP, or -1 if it can't be
## done (a move rate of 0 or less, with steps the pool doesn't already cover).
## Steps come out of the move pool first; the rest costs ceil(remaining / move_rate) groups.
func move_cost(steps: int, move_rate: int, group_ap: int = 1) -> int:
	var needed: int = maxi(0, steps - move_pool)
	if needed == 0:
		return 0
	if move_rate <= 0:
		return -1
	return _ceil_div(needed, move_rate) * group_ap


## Pays for a walk of `steps` tiles and leaves any spare steps in the move pool.
## Returns false and changes nothing if the walk is empty, impossible or unaffordable.
func spend_move(steps: int, move_rate: int, group_ap: int = 1) -> bool:
	if steps <= 0:
		return false
	var cost: int = move_cost(steps, move_rate, group_ap)
	if cost < 0 or not can_afford(cost):
		return false
	current -= cost
	@warning_ignore("integer_division")
	move_pool = move_pool + cost / group_ap * move_rate - steps
	changed.emit(current, maximum)
	return true


@warning_ignore("integer_division")
func _ceil_div(numerator: int, denominator: int) -> int:
	# Plain integer division rounds down, which would undercharge a partial step group.
	return (numerator + denominator - 1) / denominator
