class_name EffectDef
extends Resource
## One thing an ability does to whatever it hits. Abilities are lists of these, so an upgrade
## can add or swap an effect without touching code.

enum Kind { DAMAGE, APPLY_STATUS, TELEPORT, HEAL, PUSH }

@export var kind: Kind = Kind.DAMAGE
## Damage dealt (DAMAGE), health restored (HEAL) or tiles pushed (PUSH).
@export var amount: int = 0
## Status applied (APPLY_STATUS) and for how many of the target's own turns.
@export var status: StringName = &""
@export var duration: int = 1
## PUSH: damage dealt to a unit that cannot be pushed the whole way (a wall, pillar or unit behind it).
@export var blocked_damage: int = 0
## HEAL: heals every living unit on the caster's side, wherever it stands, not only those in the area.
@export var to_all_allies: bool = false
