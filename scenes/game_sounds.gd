class_name GameSounds
extends RefCounted
## The game's sounds and music, all made from one recorded guitar note (C3) by the one_note addon:
## its autoloads `Sound` (the voice pool and pitch gestures), `Sfx` (named sounds) and `Music` (a
## step sequencer). This names the game's sounds once and plays them for the views, at the
## moments the views already mark (a cast, a hit, a step, a button press).
##
## Sound never carries anything the screen does not show (the game must play fine muted), so
## every call here may do nothing: with the player's Sound setting off, or before the browser
## lets audio play (its first tap, which the title screen asks for).
## TODO(review): every sound's notes and loudness, and the theme, are first-pass picks.

## The music that loops through the run.
const THEME: Song = preload("res://audio/lair_theme.tres")

## Tunes keep their pitch: no random shift.
const TUNES: Array[StringName] = [&"upgrade", &"your_turn", &"heroes_turn", &"callout", &"victory", &"defeat"]

## Name -> a sound: [midi note, delay s, duration s] tuples (each play shifted a little in pitch,
## so repeats differ), or a Callable for glides and clusters (played as written).
## The sample is a C3 (MIDI 48); a step is an octave-and-a-half either way before it sounds odd.
static var _defs: Dictionary[StringName, Variant] = {
	# Interface
	&"click": [[79, 0.0, 0.035]],
	&"deny": [[55, 0.0, 0.06], [55, 0.08, 0.1]],
	&"upgrade": [[72, 0.0, 0.05], [76, 0.05, 0.05], [79, 0.1, 0.05], [84, 0.15, 0.2]],
	&"your_turn": [[67, 0.0, 0.08], [72, 0.08, 0.2]],
	&"heroes_turn": [[60, 0.0, 0.08], [55, 0.08, 0.2]],
	# Units
	&"step": [[40, 0.0, 0.05]],
	&"hurt": [[58, 0.0, 0.08], [53, 0.07, 0.12]],
	&"boss_hurt": func() -> void:
		_sound().play_glide(43, 36, 0.12, -4.0)
		_sound().play_note(31, 0.3, -10.0),
	&"heal": [[76, 0.0, 0.08], [83, 0.07, 0.18]],
	&"death": [[60, 0.0, 0.1], [56, 0.1, 0.1], [51, 0.2, 0.25]],
	&"boss_death": [[48, 0.0, 0.2], [44, 0.2, 0.2], [39, 0.4, 0.3], [24, 0.6, 1.6]],
	&"final_blow": func() -> void:
		_sound().play_glide(88, 50, 0.1, -4.0)
		_sound().play_note(24, 1.8, -6.0),
	&"slam": func() -> void:
		_sound().play_glide(45, 28, 0.12, -4.0)
		_sound().play_note(26, 0.6, -8.0),
	&"push": func() -> void: _sound().play_cluster(3, 55, 60, 45, 50, 0.2, -16.0, 0.06),
	&"windup": func() -> void:
		_sound().play_cluster(3, 52, 56, 64, 68, 0.45, -16.0, 0.2)
		_sound().play_glide(60, 67, 0.4, -12.0, 0.1),
	&"dodge": func() -> void: _sound().play_cluster(4, 48, 54, 66, 74, 0.25, -14.0, 0.12),
	&"interrupted": func() -> void:  # two notes a semitone apart, at once: a clang
		_sound().play_note(70, 0.12, -8.0)
		_sound().play_note(71, 0.12, -8.0),
	&"vanish": func() -> void: _sound().play_cluster(3, 60, 66, 38, 44, 0.3, -16.0, 0.12),
	&"appear": func() -> void: _sound().play_cluster(3, 40, 46, 64, 70, 0.25, -16.0, 0.08),
	# Spells, one per look (SpellFx.Style)
	&"cast_bolt": func() -> void: _sound().play_glide(64, 76, 0.14, -10.0, 0.02),
	&"cast_arrow": func() -> void:
		_sound().play_note(62, 0.08, -8.0)
		_sound().play_glide(81, 69, 0.1, -16.0),
	&"cast_fireball": func() -> void: _sound().play_cluster(4, 50, 56, 62, 70, 0.32, -16.0, 0.12),
	&"boom": func() -> void:
		_sound().play_glide(45, 28, 0.14, -2.0)
		_sound().play_note(26, 0.8, -6.0),
	&"cast_nova": func() -> void: _sound().play_cluster(5, 84, 90, 88, 96, 0.4, -18.0, 0.05),
	&"cast_wave": func() -> void: _sound().play_cluster(4, 40, 46, 58, 64, 0.3, -14.0, 0.1),
	&"cast_blink": func() -> void: _sound().play_cluster(2, 76, 80, 84, 88, 0.15, -18.0, 0.04),
	&"cast_lunge": func() -> void: _sound().play_glide(74, 50, 0.14, -10.0),
	&"cast_mote": func() -> void: _sound().play_glide(72, 79, 0.2, -14.0, 0.03),
	&"cast_smite": func() -> void:
		_sound().play_glide(88, 60, 0.12, -8.0)
		_sound().play_note(36, 0.4, -10.0),
	&"cast_prayer": func() -> void:
		for note: int in [72, 76, 79]:
			_sound().play_glide(note, note, 0.6, -16.0, 0.15),
	&"cast_taunt": func() -> void:
		_sound().play_glide(52, 58, 0.18, -8.0, 0.02)
		_sound().play_glide(53, 59, 0.18, -10.0, 0.02),
	# The fight
	&"gate_open": func() -> void:
		_sound().play_glide(30, 34, 1.0, -10.0, 0.3)
		_sound().play_glide(31, 33, 1.2, -16.0, 0.4),
	&"gate_shut": func() -> void:
		_sound().play_glide(45, 30, 0.1, -6.0)
		_sound().play_note(38, 0.12, -8.0)
		_sound().play_note(26, 0.8, -4.0),
	&"callout": [[72, 0.0, 0.06], [76, 0.06, 0.06], [79, 0.12, 0.06], [84, 0.18, 0.25]],
	&"victory": [[60, 0.0, 0.09], [60, 0.11, 0.09], [60, 0.22, 0.09], [64, 0.33, 0.14],
		[67, 0.48, 0.14], [72, 0.62, 0.5]],
	&"defeat": [[63, 0.0, 0.16], [62, 0.2, 0.16], [61, 0.4, 0.16], [48, 0.6, 0.7]],
}

## Loudness (dB) of the note sounds; those not listed play at 0. Callables set their own.
static var _volumes: Dictionary[StringName, float] = {
	&"click": -14.0, &"deny": -8.0, &"upgrade": -8.0, &"your_turn": -12.0, &"heroes_turn": -14.0,
	&"step": -20.0, &"hurt": -6.0, &"heal": -12.0, &"death": -6.0, &"boss_death": -2.0,
	&"callout": -8.0, &"victory": -4.0, &"defeat": -4.0,
}

## The player's settings: sound effects, and the music.
static var sound_on: bool = true
static var music_on: bool = true
## The latest sound played, for tests and traces.
static var last_played: StringName = &""
static var _registered: bool = false


## Takes on the player's Sound and Music settings: music starts or stops to match. Returns `feel`.
## Call it only once the player has tapped (browsers keep audio off until then).
static func configure(feel: Feel) -> Feel:
	sound_on = feel.sound
	music_on = feel.music
	var music: Node = _music()
	if music == null:
		return feel
	if not music_on:
		music.call(&"stop")
	elif not bool(music.call(&"is_playing")):
		music.call(&"play", THEME)
	return feel


## Plays the sound `sound_name`, if sound is on. `louder` adds dB to a note sound.
static func play(sound_name: StringName, louder: float = 0.0) -> void:
	if not sound_on:
		return
	var sfx: Node = _sfx()
	if sfx == null:
		return
	_register(sfx)
	last_played = sound_name
	sfx.call(&"play", String(sound_name), -1.0, _volumes.get(sound_name, 0.0) + louder)


## Stops the music and every sound now ringing. Quitting with sounds still playing leaks their
## playbacks, so the test runs call this and give the audio a couple of frames before they quit.
static func silence() -> void:
	var music: Node = _music()
	if music != null:
		music.call(&"stop")
	var sound: Node = _sound()
	if sound != null:
		for voice: Node in sound.get_children():
			(voice as AudioStreamPlayer).stop()


## Every sound the game names, for tests.
static func names() -> Array[StringName]:
	return _defs.keys()


## The cast sound for a spell's look.
static func cast_sound(style: SpellFx.Style) -> StringName:
	return StringName("cast_" + str(SpellFx.Style.keys()[style]).to_lower())


static func _register(sfx: Node) -> void:
	if _registered:
		return
	_registered = true
	for sound_name: StringName in _defs:
		sfx.call(&"register", String(sound_name), _defs[sound_name], 0.0 if sound_name in TUNES else 0.5)


static func _sfx() -> Node:
	return _autoload(^"/root/Sfx")


static func _music() -> Node:
	return _autoload(^"/root/Music")


static func _sound() -> Node:
	return _autoload(^"/root/Sound")


## An addon autoload, looked up by path: the game still runs (silent) if the addon is missing.
static func _autoload(path: NodePath) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(path) if tree != null else null
