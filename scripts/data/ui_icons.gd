class_name UiIcons
extends Resource
## Icons for the HUD that do not belong to a spell, upgrade or unit. Every slot may be empty;
## the HUD then falls back to text. See art/icons/README.md for how to swap art in.

@export var end_turn: Texture2D
@export var cancel: Texture2D
@export var speed: Texture2D
## On upgrade cards that change no spell (Vitality, Deep Reserves...).
@export var passive: Texture2D
## By status id (&"burning", &"chilled", &"taunted", &"rooted", &"stunned"): drawn over units.
@export var statuses: Dictionary[StringName, Texture2D] = {}
