class_name PartyDef
extends Resource
## One authored hero party: who the boss faces in an encounter. Order is placement order.

@export var heroes: Array[UnitDef] = []
## Veteran traits, one per hero in the same order (or fewer: the rest have none). Encounter 6.
@export var traits: Array[UpgradeDef] = []
