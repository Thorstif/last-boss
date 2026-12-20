class_name GameSounds
extends RefCounted
## The game's sounds and music, all made from one recorded guitar note (C3) by the one_note addon:
## its autoload `Sound` (the voice pool and the note, glide and cluster gestures). The sounds
## themselves are data (SoundBook, data/sounds.tres); this plays them for the views, at the moments
## the views already mark (a cast, a hit, a step, a button press). The music is a layered theme
## (MusicTheme, audio/battle_theme.tres) played by one LayeredMusic node, whose layers follow the
## fight's mood: calm between fights, your turn, the heroes' turn, and a wind-up pending.
##
## Sound never carries anything the screen does not show (the game must play fine muted), so
## every call here may do nothing: with the player's Sound setting off, or before the browser
## lets audio play (its first tap, which the title screen asks for).
##
## How they were made: every note is in D minor, the music's key. Phone speakers play little
## under about 300 Hz, so a sound's weight sits on MIDI 50-62 and anything deeper is a quiet
## extra for headphones. Loudness follows importance: warnings and big hits loudest, then hits,
## deaths and spells, then the taps heard all game long. `tools/render_sounds.py` measures them.
## TODO(review): every sound's notes and loudness, and the theme, are picked by measurement only.

## The music that loops through the run.
const THEME: MusicTheme = preload("res://audio/battle_theme.tres")
const BOOK_PATH: String = "res://data/sounds.tres"
## The sounds.
const BOOK: SoundBook = preload(BOOK_PATH)

## A fresh copy of the sounds from disk, when the sound board reloads them to try edits without a
## restart; null plays BOOK. Cleared again when the board closes (a resource held in a static
## at exit counts as leaked).
static var reloaded: SoundBook = null
## The player's settings: sound effects, and the music.
static var sound_on: bool = true
static var music_on: bool = true
## The latest sound played, for tests and traces.
static var last_played: StringName = &""
## Plays the theme; made on first use, under the tree's root so it outlives scenes.
static var _music: LayeredMusic = null
## The browser has been asked to play our audio as media (see `_wake_web_audio`).
static var _web_audio_woken: bool = false


## Takes on the player's Sound and Music settings: music starts or stops to match. Returns `feel`.
## Call it only once the player has tapped (browsers keep audio off until then).
static func configure(feel: Feel) -> Feel:
	sound_on = feel.sound
	music_on = feel.music
	set_music(music_on)
	return feel


## Plays the sound `sound_name`, if sound is on. `louder` adds dB to all of it.
static func play(sound_name: StringName, louder: float = 0.0) -> void:
	if sound_on:
		audition(sound_name, louder)


## Plays the sound `sound_name` whatever the settings (the sound board).
static func audition(sound_name: StringName, louder: float = 0.0) -> void:
	var sound: Dictionary = book().sounds.get(String(sound_name), {})
	var voice: Node = _sound()
	if sound.is_empty() or voice == null:
		return
	_wake_web_audio()
	last_played = sound_name
	var jitter: float = float(sound.get("jitter", 0.0))
	var shift: float = randf_range(-jitter, jitter)  # one shift for the whole sound keeps its intervals
	var volume: float = float(sound.get("volume", 0.0)) + louder
	for step: Array in sound.get("steps", []):
		var delay: float = float(step[1])
		if delay <= 0.0:
			_step(voice, step, shift, volume)
		else:
			voice.get_tree().create_timer(delay).timeout.connect(_step.bind(voice, step, shift, volume))


## Starts the theme (if it is not already playing) or stops it.
static func set_music(on: bool) -> void:
	var music: LayeredMusic = _music_player()
	if music == null:
		return
	if not on:
		music.stop()
	elif not music.is_playing():
		_wake_web_audio()
		music.play(THEME)


## The music's mood: "calm" (menus, between fights), "plan" (your turn) or "heroes" (theirs), and
## whether a hero's wind-up is pending. Its layers fade to match over a second or two.
static func set_mood(mood: StringName, danger: bool = false) -> void:
	var music: LayeredMusic = _music_player()
	if music != null:
		music.set_mood(mood, danger)


static func music_playing() -> bool:
	return is_instance_valid(_music) and _music.is_playing()


## "calm", "plan", "heroes" or "danger": what the music is set to now.
static func music_mood() -> StringName:
	return _music.mood() if is_instance_valid(_music) else &"calm"


## Every sound in the book, in its order.
static func names() -> Array[StringName]:
	var all: Array[StringName] = []
	for sound_name: String in book().sounds:
		all.append(StringName(sound_name))
	return all


## The sounds in play: the reloaded copy, if any, else BOOK.
static func book() -> SoundBook:
	return reloaded if reloaded != null else BOOK


## The cast sound for a spell's look.
static func cast_sound(style: SpellFx.Style) -> StringName:
	return StringName("cast_" + str(SpellFx.Style.keys()[style]).to_lower())


## The sound for a status taking hold, or &"" for none.
static func status_sound(status: StringName) -> StringName:
	match status:
		Status.BURNING:
			return &"burn"
		Status.CHILLED:
			return &"chill"
		Status.ROOTED:
			return &"root"
		Status.STUNNED:
			return &"stun"
	return &""


## Stops the music and every sound now ringing. Quitting with sounds still playing leaks their
## playbacks, so the test runs call this and give the audio a couple of frames before they quit.
static func silence() -> void:
	set_music(false)
	var voice: Node = _sound()
	if voice != null:
		for player: Node in voice.get_children():
			(player as AudioStreamPlayer).stop()


static func _step(voice: Node, step: Array, shift: float, volume: float) -> void:
	match str(step[0]):
		"note":
			voice.call(&"play_note", float(step[2]) + shift, float(step[3]), float(step[4]) + volume)
		"glide":
			voice.call(&"play_glide", float(step[2]) + shift, float(step[3]) + shift, float(step[4]),
				float(step[5]) + volume, float(step[6]))
		"cluster":
			voice.call(&"play_cluster", int(step[2]), float(step[3]) + shift, float(step[4]) + shift,
				float(step[5]) + shift, float(step[6]) + shift, float(step[7]), float(step[8]) + volume,
				float(step[9]))


## On an iPhone, Safari mutes web audio entirely while the ring/silent switch is on silent, which
## is how many people keep their phone. Declaring the page a playback app (iOS 17+, the
## `navigator.audioSession` API) makes it play like a video does. Elsewhere this does nothing.
## TODO(review): "playback" also pauses other audio (a podcast, Spotify) while the game plays;
## "ambient" would mix with it but go silent again on the switch.
static func _wake_web_audio() -> void:
	if _web_audio_woken or not OS.has_feature("web"):
		return
	_web_audio_woken = true
	JavaScriptBridge.eval("if (navigator.audioSession) { navigator.audioSession.type = 'playback'; }", true)


static func _sound() -> Node:
	return _autoload(^"/root/Sound")


## The music player, made and put under the root on first use. Null without the addon (silent).
static func _music_player() -> LayeredMusic:
	if is_instance_valid(_music):
		return _music
	if _sound() == null:
		return null
	_music = LayeredMusic.new()
	_music.name = "LayeredMusic"
	_sound().get_tree().root.add_child.call_deferred(_music)  # the root may be busy adding a scene
	return _music


## An addon autoload, looked up by path: the game still runs (silent) if the addon is missing.
static func _autoload(path: NodePath) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(path) if tree != null else null
