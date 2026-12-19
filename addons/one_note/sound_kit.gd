class_name SoundKit
extends Resource
## The one recorded note every sound in the game is built from.

@export var sample: AudioStream
@export var base_note: int = 60  ## MIDI note the sample was recorded at (60 = C4, 48 = C3).
@export var voices: int = 24  ## Pool size; drones and clusters eat voices fast.
@export var bus: StringName = &"Master"
