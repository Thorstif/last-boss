class_name HeroProfile
extends Resource
## How one hero role weighs its options. The AI is the same code for every hero; only these
## numbers differ. All values are placeholder tuning to adjust in the grey-box.

## Score per point of damage dealt, and a bonus for a kill.
@export var damage_weight: float = 1.0
@export var kill_bonus: float = 5.0
## Score per point of health restored, and a bonus for healing an ally below `dying_fraction`.
@export var heal_weight: float = 0.0
@export var save_bonus: float = 4.0
@export var dying_fraction: float = 0.35
## The distance from the nearest enemy this role wants to end at, and the score lost per tile off it.
@export var preferred_range: int = 1
@export var range_weight: float = 1.0
## Score for standing closer to the enemy than the weakest ally (a tank screening the back line).
@export var protection_weight: float = 0.0
## Score lost for ending where an enemy can see you and is in its reach.
@export var exposure_weight: float = 0.0
## Score lost per ally within 1 tile of where the hero ends (area spells punish clumps).
@export var clump_penalty: float = 0.0
## Half-width of the seeded noise added to every candidate so heroes are not robotic.
@export var noise: float = 0.3
## Score for taunting the enemy while an ally stands where it can see and reach them.
@export var taunt_weight: float = 0.0
## Score for ending a move lined up on the boss with a wind-up ready to declare.
@export var windup_weight: float = 0.0
## Score lost for ending on a ground effect such as burning ground.
## TODO(review): 1.0 for every role is a guess; see DECISIONS_TO_REVIEW.md.
@export var hazard_penalty: float = 1.0
