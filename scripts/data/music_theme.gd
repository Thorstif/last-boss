class_name MusicTheme
extends Resource
## A piece of layered music for the one_note addon's single recorded note: tracks that all play in
## step, each faded in or out by the mood of the moment. LayeredMusic plays it;
## `tools/render_sounds.py --music` renders and measures it offline; `tools/compose_theme.py` writes
## the game's theme from its score.
##
## `layers`: name -> {"track": String, "volume": dB, "moods": Array of mood names it plays in}.
## A track is step tokens separated by spaces, as the addon's songs: a note ("D4", "F#3", "Bb2"),
## "." for a rest, "-" to hold the note before one more step. Each track loops on its own length.
## Moods are "calm", "plan" and "heroes"; "danger" is laid over whichever is on.

## Token values `parse` gives besides MIDI notes.
const REST: int = -1
const HOLD: int = -2
const LETTERS: Dictionary[String, int] = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
const MOODS: Array[StringName] = [&"calm", &"plan", &"heroes", &"danger"]

@export var bpm: float = 88.0
## 2 = each step is an eighth note.
@export var steps_per_beat: int = 2
@export var layers: Dictionary = {}


## Seconds per step.
func step_seconds() -> float:
	return 60.0 / maxf(bpm, 1.0) / maxi(steps_per_beat, 1)


## A track's steps: MIDI notes, REST or HOLD. A bad token is -100 (see `problem`).
static func parse(track: String) -> PackedInt32Array:
	var steps := PackedInt32Array()
	for token: String in track.split(" ", false):
		if token == ".":
			steps.append(REST)
		elif token == "-":
			steps.append(HOLD)
		else:
			steps.append(note_number(token))
	return steps


## "C4" -> 60, "Bb3" -> 58, "F#2" -> 42; -100 for anything else.
static func note_number(token: String) -> int:
	var letter: String = token.left(1)
	if not LETTERS.has(letter):
		return -100
	var semitone: int = LETTERS[letter]
	var octave: String = token.substr(1)
	if octave.begins_with("#"):
		semitone += 1
		octave = octave.substr(1)
	elif octave.begins_with("b"):
		semitone -= 1
		octave = octave.substr(1)
	if not octave.is_valid_int():
		return -100
	return semitone + (octave.to_int() + 1) * 12


## What is wrong with the layer `layer_name`, or "" if it is well formed.
func problem(layer_name: String) -> String:
	var layer: Variant = layers.get(layer_name)
	if not layer is Dictionary or not (layer as Dictionary).get("track") is String:
		return "%s: not a layer" % layer_name
	var steps: PackedInt32Array = parse((layer as Dictionary)["track"])
	if steps.is_empty():
		return "%s: no steps" % layer_name
	if steps.has(-100):
		return "%s: a bad note at step %d" % [layer_name, steps.find(-100)]
	for mood: Variant in (layer as Dictionary).get("moods", []):
		if not MOODS.has(StringName(str(mood))):
			return "%s: unknown mood %s" % [layer_name, mood]
	return ""
