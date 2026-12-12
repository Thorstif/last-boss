class_name Status
extends RefCounted
## Status ids and the numbers the rules need for them. Durations count the afflicted unit's
## own turns. Burning ticks at the start of its turn; every status loses a turn at the end.

const BURNING: StringName = &"burning"
const CHILLED: StringName = &"chilled"
## Single-target abilities must target the taunter. Lasts one of the taunted unit's own turns.
const TAUNTED: StringName = &"taunted"

## Damage Burning deals at the start of the unit's turn.
const BURN_DAMAGE: int = 2
## What each group of steps costs a Chilled unit, in AP (normally 1): at 1 tile per AP, every
## step costs 2.
## TODO(review): Chilled used to take 1 tile per AP off the move rate; see DECISIONS_TO_REVIEW.md.
const CHILL_STEP_AP: int = 2
## Cannot move or teleport.
const ROOTED: StringName = &"rooted"
## Skips its next turn and loses any wind-up.
const STUNNED: StringName = &"stunned"

## Control statuses: a unit cannot receive one of these again on its turn right after the last
## one ends, so two Knights cannot chain Taunt and repeat stuns cannot lock a unit out.
## TODO(review): adopted the design's proposed one-turn immunity rule; see DECISIONS_TO_REVIEW.md.
const CONTROL: Array[StringName] = [STUNNED, ROOTED, TAUNTED]
