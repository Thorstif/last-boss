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
## Applies to every ability carrying this tag instead of one ability (Pyromaniac: fire). Such an
## upgrade is a passive and takes no slot.
@export var attaches_to_tag: StringName = &""
## Effects added after the ability's own (Chain Bolt, Glacial, Afterimage, Lingering Flames).
@export var extra_effects: Array[EffectDef] = []
## Swap the ability's targeting shape (Piercing Bolt turns Arcane Bolt into a line).
@export var replace_shape: bool = false
@export var new_shape: AbilityDef.Shape = AbilityDef.Shape.UNIT
## The build it belongs to (pyromancer, frostbinder, arcanist, phantom). Owning two of a build
## makes offers lean towards a third.
@export var build: StringName = &""
## Shown on the upgrade's card. Null: the card shows its spell's icon (or none for a passive).
@export var icon: Texture2D
