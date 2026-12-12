class_name UnitDef
extends Resource
## A kind of unit, as data: shared by every battle and never changed at runtime.
## Starting values to tune in the grey-box, taken from the systems document.

@export var id: StringName = &""
@export var display_name: String = ""
@export var max_hp: int = 10
## AP gained each turn, and how many unused AP carry over (boss 6 and 2, heroes 4 and 0).
@export var ap_per_turn: int = 4
@export var ap_bank_max: int = 0
## Tiles walked per AP spent on movement. 1 for everyone: each step costs a whole AP.
## TODO(review): was 2 (the Ranger 3); see DECISIONS_TO_REVIEW.md.
@export var move_rate: int = 1
@export var initiative: int = 10
## Placeholder body colour until real art: violet for the boss, a team colour per hero.
@export var color: Color = Color.WHITE
@export var abilities: Array[AbilityDef] = []
## How a hero chooses its actions. Null for units the player controls.
@export var ai_profile: HeroProfile
## Shield points restored at the start of each of this unit's turns (Shield Wall, Arcane Ward).
@export var shield_per_turn: int = 0
## AP refunded each time one of this unit's abilities kills (Soul Siphon).
@export var ap_per_kill: int = 0
## A veteran's trait, shown on its card. Empty for ordinary units.
@export var trait_name: String = ""
## Shown on the turn-order strip. Null: the unit's initial.
@export var portrait: Texture2D
