class_name Song
extends Resource
## A looping step-sequencer song. See the README for the track syntax.

@export var bpm := 120.0
@export var steps_per_beat := 2  ## 2 = eighth notes.
@export var tracks: PackedStringArray  ## One note string per track; each loops by its own length.
@export var volumes: PackedFloat32Array  ## Per-track dB; missing entries default to -10.
