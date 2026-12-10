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
## Tiles walked per AP spent on movement.
@export var move_rate: int = 2
@export var initiative: int = 10
## Placeholder body colour until real art: violet for the boss, a team colour per hero.
@export var color: Color = Color.WHITE
@export var abilities: Array[AbilityDef] = []
## How a hero chooses its actions. Null for units the player controls.
@export var ai_profile: HeroProfile
