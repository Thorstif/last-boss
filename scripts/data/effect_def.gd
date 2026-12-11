class_name EffectDef
extends Resource
## One thing an ability does to whatever it hits. Abilities are lists of these, so an upgrade
## can add or swap an effect without touching code.

## REMOVE_STATUS: takes `status` off allies in the area (Cleanse).
## CHAIN: each enemy hit passes half the ability's damage to the nearest other enemy within `reach`.
## BLAST_AT_ORIGIN: `amount` damage to enemies within `reach` of the tile the caster started on.
## SPAWN_GROUND: leaves `status` (for `duration`) on the area's tiles for `lasts` of the caster's turns.
enum Kind {
	DAMAGE, APPLY_STATUS, TELEPORT, HEAL, PUSH,
	REMOVE_STATUS, CHAIN, BLAST_AT_ORIGIN, SPAWN_GROUND,
}

@export var kind: Kind = Kind.DAMAGE
## Damage dealt (DAMAGE, BLAST_AT_ORIGIN), health restored (HEAL) or tiles pushed (PUSH; below
## zero pulls towards the caster).
@export var amount: int = 0
## Status applied (APPLY_STATUS) and for how many of the target's own turns.
@export var status: StringName = &""
@export var duration: int = 1
## PUSH: damage dealt to a unit that cannot be pushed the whole way (a wall, pillar or unit behind it).
@export var blocked_damage: int = 0
## HEAL: heals every living unit on the caster's side, wherever it stands, not only those in the area.
@export var to_all_allies: bool = false
## Only hits units that had this status before the cast began (Glacial: Chilled; Pyromaniac: Burning).
@export var only_if_status: StringName = &""
## CHAIN: how far the bolt jumps. BLAST_AT_ORIGIN: the blast's radius.
@export var reach: int = 0
## SPAWN_GROUND: how many of the caster's turns the ground lasts.
@export var lasts: int = 0
