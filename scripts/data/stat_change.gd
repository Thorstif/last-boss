class_name StatChange
extends Resource
## One number an upgrade changes. Applied by adding `amount`, then clamping (cost never drops
## under 1 AP, nothing else goes below 0).

enum Stat {
	RADIUS, COOLDOWN, AP_COST, RANGE,
	## Added to every damage effect of the ability.
	DAMAGE,
	## Added to every status the ability applies, in turns.
	STATUS_DURATION,
	## Boss-wide stats; `ability_id` is ignored.
	BOSS_AP_PER_TURN, BOSS_MAX_HP,
}

## The ability this changes, empty for the boss-wide stats.
@export var ability_id: StringName = &""
@export var stat: Stat = Stat.RADIUS
@export var amount: int = 0
