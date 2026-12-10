class_name EffectDef
extends Resource
## One thing an ability does to whatever it hits. Abilities are lists of these, so an upgrade
## can add or swap an effect without touching code.

enum Kind { DAMAGE, APPLY_STATUS, TELEPORT, HEAL }

@export var kind: Kind = Kind.DAMAGE
## Damage dealt (DAMAGE) or health restored (HEAL).
@export var amount: int = 0
## Status applied (APPLY_STATUS) and for how many of the target's own turns.
@export var status: StringName = &""
@export var duration: int = 1
