extends Node
## Autoload "Sfx": named sounds. A sound is either data, an Array of
## [midi_note, delay_sec, duration_sec] tuples, or code, a Callable.

const DEFAULT_JITTER := 0.5

var _sounds := {}
var _jitter := {}  # semitones per sound name
# Looked up by path, not by the global name, so the addon parses before the plugin is enabled.
@onready var _sound: Node = get_node("/root/Sound")


func _ready() -> void:
	register("jump", [[60, 0.00, 0.06], [67, 0.05, 0.10]])
	register("pickup", [[72, 0.00, 0.05], [76, 0.05, 0.05], [79, 0.10, 0.08]])
	register("hurt", [[58, 0.00, 0.08], [53, 0.07, 0.12]])
	register("death", [[60, 0.00, 0.10], [56, 0.10, 0.10], [51, 0.20, 0.25]])
	register("click", [[84, 0.00, 0.03]])
	register("confirm", [[72, 0.00, 0.04], [79, 0.04, 0.06]])
	register("deny", [[55, 0.00, 0.06], [55, 0.08, 0.10]])
	# Jingles are tunes: no jitter.
	register("victory", [[60, 0.00, 0.09], [60, 0.11, 0.09], [60, 0.22, 0.09],
			[64, 0.33, 0.14], [67, 0.48, 0.14], [72, 0.62, 0.50]], 0.0)
	register("defeat", [[63, 0.00, 0.16], [62, 0.20, 0.16], [61, 0.40, 0.16], [48, 0.60, 0.70]], 0.0)


## Adds a sound, or replaces one with the same name (games may override the defaults).
## jitter: each play shifts the whole sound by a random amount up to ±jitter semitones, so
## repeats don't sound identical. Use 0 for jingles and other tunes.
func register(sfx_name: String, sound: Variant, jitter := DEFAULT_JITTER) -> void:
	if not (sound is Array or sound is Callable):
		push_warning("one_note: Sfx '%s' must be an Array of [note, delay, duration] or a Callable." % sfx_name)
		return
	_sounds[sfx_name] = sound
	_jitter[sfx_name] = jitter


func has(sfx_name: String) -> bool:
	return _sounds.has(sfx_name)


func names() -> PackedStringArray:
	return PackedStringArray(_sounds.keys())


## jitter < 0 uses the sound's registered jitter. jitter and volume_db apply to data sounds
## only; a Callable plays as written.
func play(sfx_name: String, jitter := -1.0, volume_db := 0.0) -> void:
	if not _sounds.has(sfx_name):
		push_warning("one_note: unknown Sfx '%s'." % sfx_name)
		return
	var sound: Variant = _sounds[sfx_name]
	if sound is Callable:
		(sound as Callable).call()
		return
	var amount: float = _jitter[sfx_name] if jitter < 0.0 else jitter
	var shift := randf_range(-amount, amount)  # one shift for the whole sound keeps its intervals
	for t: Array in sound:
		_play_later(float(t[0]) + shift, float(t[1]), float(t[2]), volume_db)


func _play_later(note: float, delay: float, duration: float, volume_db: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	_sound.play_note(note, duration, volume_db)
