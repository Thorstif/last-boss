extends Node
## Autoload "Music": a text step sequencer. Tokens: C4 / F#3 / Eb4 = note, . = rest, - = hold.

const _LETTERS := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
const _HOLD := "hold"

var _tracks: Array[Array] = []  # parsed steps per track: null = rest, int = note, "hold" = sustain
var _volumes := PackedFloat32Array()
var _step := 0
var _timer: Timer
@onready var _sound: Node = get_node("/root/Sound")  # by path: see sfx.gd


func _ready() -> void:
	_timer = Timer.new()
	add_child(_timer)
	_timer.timeout.connect(_tick)


func play(song: Song) -> void:
	stop()
	if song == null:
		return
	for track in song.tracks:
		_tracks.append(_parse(track))
	_volumes = song.volumes
	_timer.wait_time = 60.0 / maxf(song.bpm, 1.0) / maxi(song.steps_per_beat, 1)
	_step = 0
	_tick()
	_timer.start()


func stop() -> void:
	_timer.stop()
	_tracks.clear()


func is_playing() -> bool:
	return not _timer.is_stopped()


## "C4" -> 60, "Eb4" -> 63, "F#3" -> 54. Returns -1 for anything else.
static func note_to_midi(token: String) -> int:
	var letter := token.left(1).to_upper()
	if not _LETTERS.has(letter):
		return -1
	var semitone: int = _LETTERS[letter]
	var octave := token.substr(1)
	if octave.begins_with("#"):
		semitone += 1
		octave = octave.substr(1)
	elif octave.begins_with("b"):
		semitone -= 1
		octave = octave.substr(1)
	if not octave.is_valid_int():
		return -1
	return semitone + (octave.to_int() + 1) * 12


func _parse(track: String) -> Array:
	var steps := []
	for token in track.split(" ", false):
		if token == ".":
			steps.append(null)
		elif token == "-":
			steps.append(_HOLD)
		else:
			var note := note_to_midi(token)
			if note < 0:
				push_warning("one_note: bad music token '%s', played as a rest." % token)
				steps.append(null)
			else:
				steps.append(note)
	return steps


func _tick() -> void:
	for i in _tracks.size():
		var steps: Array = _tracks[i]
		if steps.is_empty():
			continue
		var idx := _step % steps.size()
		# Type checks only: comparing an int step to "hold" with == is a runtime error.
		if steps[idx] is int:
			var volume := _volumes[i] if i < _volumes.size() else -10.0
			_sound.play_note(steps[idx], _note_duration(steps, idx), volume)
	_step += 1


func _note_duration(steps: Array, idx: int) -> float:
	var count := 1
	for k in range(1, steps.size()):
		if steps[(idx + k) % steps.size()] is String:
			count += 1
		else:
			break
	return count * _timer.wait_time
