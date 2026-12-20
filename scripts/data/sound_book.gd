class_name SoundBook
extends Resource
## The game's sounds as data, played by GameSounds through the one_note addon from one recorded
## note. `tools/render_sounds.py` renders and measures them offline; the sound board (the
## title's Sound test) plays them in the game.
##
## `sounds`: name -> {"group": String, "when": when the game plays it (shown on the sound board),
## "volume": dB added to every step, "jitter": semitones each play is shifted by at random (0 for
## tunes), "steps": Array of steps}. A step's second value is
## its delay in seconds; notes are MIDI numbers (the sample is a C3, 48) and loudness is dB:
##   ["note", delay, note, duration, db]
##   ["glide", delay, from_note, to_note, duration, db, attack]    attack > 0 fades it in
##   ["cluster", delay, count, from_low, from_high, to_low, to_high, duration, db, attack]
## A cluster is `count` glides with random start and end notes in those ranges: a detuned smear
## that reads as noise (whooshes, crackles).

const KINDS: Dictionary[String, int] = {"note": 5, "glide": 7, "cluster": 10}

@export var sounds: Dictionary = {}


## What is wrong with the sound `sound_name`, or "" if it is well formed.
func problem(sound_name: String) -> String:
	var sound: Variant = sounds.get(sound_name)
	if not sound is Dictionary or not (sound as Dictionary).get("steps") is Array:
		return "%s: not a sound" % sound_name
	for step: Variant in (sound as Dictionary)["steps"]:
		if not step is Array or (step as Array).is_empty() or not KINDS.has(str((step as Array)[0])):
			return "%s: unknown step %s" % [sound_name, step]
		if (step as Array).size() != KINDS[str((step as Array)[0])]:
			return "%s: %s takes %d values" % [sound_name, (step as Array)[0], KINDS[str((step as Array)[0])]]
	return ""
