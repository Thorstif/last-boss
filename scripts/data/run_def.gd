class_name RunDef
extends Resource
## The shape of a run: its encounter slots in order, and how much the boss heals after a win.

@export var slots: Array[EncounterSlotDef] = []
## Share of the boss's maximum health restored after each win. A tuning knob: too low ends runs
## early, too high removes the attrition that makes every fight matter.
@export_range(0.0, 1.0) var heal_fraction: float = 0.3
## Every upgrade that can be offered between fights. After each win the run offers 3 of the ones still takeable.
@export var upgrade_pool: Array[UpgradeDef] = []
## Heroes' names and lines, and the tavern's words. Optional: without it heroes go unnamed.
@export var lore: LoreDef
