class_name AbilityDef
extends Resource
## An ability as data: a cost, a cooldown, a targeting rule and a list of effects.
## Boss and hero abilities share this model; nothing about a specific ability lives in code.

## SELF: no choice, centred on the caster. UNIT: one enemy unit. TILE: any floor tile.
## ALLY: one living unit on the caster's own side (the caster included).
## LINE: a lane from the caster in one of the 8 directions, `cast_range` tiles long and stopping at
## walls and pillars; the target is any tile of the lane and only picks the direction.
enum Shape { SELF, UNIT, TILE, ALLY, LINE }

@export var id: StringName = &""
@export var display_name: String = ""
@export var ap_cost: int = 1
## Own turns that must pass before it can be cast again (0 = no cooldown).
@export var cooldown: int = 0
## Furthest target, in tiles (8-way distance). Ignored for SELF.
@export var cast_range: int = 1
@export var shape: Shape = Shape.UNIT
## Tiles around the target (or the caster, for SELF) that are affected: 0 is just the one tile.
@export var radius: int = 0
@export var needs_sight: bool = true
## TILE only: the chosen tile must hold no unit (Blink).
@export var must_be_empty: bool = false
@export var effects: Array[EffectDef] = []
## Tags such as fire, frost, arcane: what upgrades and statuses hook into.
@export var tags: Array[StringName] = []
## A strong move that is declared, not cast: it marks its tiles, ends the turn, and resolves at the
## start of the caster's next turn against whatever stands there then.
@export var is_windup: bool = false
## Shown on the spell's button and its upgrade cards. Null: text only.
@export var icon: Texture2D
