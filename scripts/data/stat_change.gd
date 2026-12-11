class_name StatChange
extends Resource
## One number an upgrade changes. Across all upgrades every add happens first, then every
## multiply, then the result is clamped (cost never under 1 AP, cooldown and radius never under 0).

enum Stat {
	RADIUS, COOLDOWN, AP_COST, RANGE,
	## Added to every damage effect of the ability.
	DAMAGE,
	## Added to every status the ability applies, in turns.
	STATUS_DURATION,
	## Unit-wide stats; `ability_id` is ignored.
	BOSS_AP_PER_TURN, BOSS_MAX_HP, SHIELD_PER_TURN, AP_PER_KILL,
	## The tiles a PUSH effect moves (negative pulls), and its damage when blocked.
	PUSH_DISTANCE, BLOCKED_DAMAGE,
}

## The ability this changes, empty for the boss-wide stats.
@export var ability_id: StringName = &""
@export var stat: Stat = Stat.RADIUS
@export var amount: int = 0
## Multiplies the stat after every add (Shockwave: blocked damage x2; Gravity Well: push x-1).
@export var multiplier: float = 1.0
