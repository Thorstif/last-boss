class_name UpgradeDef
extends Resource
## An upgrade as data: what it is called and which numbers it changes. No ability code ever asks
## whether a named upgrade is owned; owned upgrades are applied to a copy of the boss's data.

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
## The ability it attaches to (it then uses one of that ability's 2 slots), or empty for a passive,
## which is unlimited.
@export var attaches_to: StringName = &""
@export var changes: Array[StatChange] = []
