class_name Babbler
extends Node
## Animalese-style speech. Attach to an NPC and call say("text").

signal finished

@export var base_note := 64.0  ## Voice centre (keep around 60–65 for a C3 sample).
@export var range_semitones := 4.0  ## Wobble: narrow = gruff, wide = excitable.
@export var note_length := 0.07
@export var chars_per_note := 2
@export var volume_db := -6.0

var _speaking := false
@onready var _sound: Node = get_node("/root/Sound")  # by path: see sfx.gd


func is_speaking() -> bool:
	return _speaking


## Ignored while already speaking. A question rises over its last 30%.
func say(text: String) -> void:
	if _speaking or not is_inside_tree():
		return
	_speaking = true
	var question := text.strip_edges().ends_with("?")
	var step := maxi(chars_per_note, 1)
	var i := 0
	while i < text.length():
		var chunk := text.substr(i, step)
		var wait := note_length * 0.9
		if _has_any(chunk, ".,!?;"):
			wait = 0.12
		elif chunk.contains(" "):
			wait = 0.05
		else:
			var note := base_note + randf_range(-range_semitones, range_semitones)
			var progress := float(i) / text.length()
			if question and progress > 0.7:
				note += (progress - 0.7) / 0.3 * 5.0
			_sound.play_note(note, note_length, volume_db)
		await get_tree().create_timer(wait).timeout
		if not is_inside_tree():  # NPC left the scene mid-sentence
			break
		i += step
	_speaking = false
	finished.emit()


static func _has_any(chunk: String, chars: String) -> bool:
	for c in chunk:
		if chars.contains(c):
			return true
	return false
