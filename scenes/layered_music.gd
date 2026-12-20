class_name LayeredMusic
extends Node
## Plays a MusicTheme: every layer in step, each fading in or out with the mood. Notes go through
## the one_note addon's `Sound` voice pool. A fade only changes how loud new notes start (they
## are plucks), so the music shifts within a beat or two without a seam. GameSounds owns the one
## instance and keeps it under the tree's root, so it plays on across scenes.

## Layers fade by this much a second; "off" is OFF_DB below full.
const FADE_DB_PER_SECOND: float = 18.0
const OFF_DB: float = -40.0
## Quieter than this, a layer's notes are not played at all.
const SILENT_DB: float = -36.0

var _theme: MusicTheme = null
var _tracks: Dictionary[String, PackedInt32Array] = {}
## Layer name -> how far below its volume it plays now (0 = full, OFF_DB = off).
var _gains: Dictionary[String, float] = {}
var _mood: StringName = &"calm"
var _danger: bool = false
var _step: int = 0
var _timer: Timer


func _init() -> void:
	_timer = Timer.new()
	_timer.name = "Tick"
	add_child(_timer)
	_timer.timeout.connect(_tick)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if _theme != null:
		_timer.start()


## Starts `theme` from its first step, layers at the current mood without a fade in.
func play(theme: MusicTheme) -> void:
	stop()
	if theme == null:
		return
	_theme = theme
	for layer_name: String in theme.layers:
		_tracks[layer_name] = MusicTheme.parse(str((theme.layers[layer_name] as Dictionary)["track"]))
		_gains[layer_name] = target_db(layer_name)
	_timer.wait_time = theme.step_seconds()
	_step = 0
	if is_inside_tree():
		_tick()
		_timer.start()


func stop() -> void:
	_timer.stop()
	_theme = null
	_tracks.clear()
	_gains.clear()


func is_playing() -> bool:
	return _theme != null


## "calm" (menus, between fights), "plan" (your turn) or "heroes" (theirs); `danger` while a
## hero's wind-up is pending. Layers fade to match.
func set_mood(mood: StringName, danger: bool) -> void:
	_mood = mood
	_danger = danger


func mood() -> StringName:
	return &"danger" if _danger else _mood


## Where the layer `layer_name` is heading: 0 dB if it plays in the current mood, else OFF_DB.
func target_db(layer_name: String) -> float:
	if _theme == null or not _theme.layers.has(layer_name):
		return OFF_DB
	var moods: Array = (_theme.layers[layer_name] as Dictionary).get("moods", [])
	return 0.0 if moods.has(String(_mood)) or (_danger and moods.has("danger")) else OFF_DB


## Layer name -> how far below full it plays right now, for tests and traces.
func gains() -> Dictionary[String, float]:
	return _gains.duplicate()


## Moves every layer's fade on by `seconds` (the tick does this; tests call it directly).
func fade(seconds: float) -> void:
	for layer_name: String in _gains:
		_gains[layer_name] = move_toward(_gains[layer_name], target_db(layer_name), FADE_DB_PER_SECOND * seconds)


func _tick() -> void:
	if _theme == null:
		return
	fade(_timer.wait_time)
	var sound: Node = get_node_or_null(^"/root/Sound")
	if sound == null:
		return
	for layer_name: String in _tracks:
		var steps: PackedInt32Array = _tracks[layer_name]
		var note: int = steps[_step % steps.size()]
		if note < 0 or _gains[layer_name] <= SILENT_DB:
			continue
		var volume: float = float((_theme.layers[layer_name] as Dictionary).get("volume", -20.0))
		sound.call(&"play_note", note, _held_steps(steps, _step % steps.size()) * _timer.wait_time,
			volume + _gains[layer_name])
	_step += 1


## How many steps the note at `index` lasts: itself and the holds after it.
static func _held_steps(steps: PackedInt32Array, index: int) -> int:
	var count: int = 1
	while count < steps.size() and steps[(index + count) % steps.size()] == MusicTheme.HOLD:
		count += 1
	return count
