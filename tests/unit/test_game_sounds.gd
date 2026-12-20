extends GutTest
## The game's sounds (GameSounds over the one_note addon): every name plays, every spell look
## has a cast sound, and the player's Sound and Music settings are obeyed. And the music: the
## theme is well formed and in key, and its layers fade with the mood.

## Pitch classes the theme may use: D minor, its raised seventh (C#) and the flat second (Eb).
const THEME_KEY: Array[int] = [2, 4, 5, 7, 9, 10, 0, 1, 3]

const SETTINGS := "user://test_game_sounds_settings.json"


func before_each() -> void:
	GameSounds.configure(_feel(true, true))


func after_all() -> void:
	GameSounds.configure(_feel(true, false))  # no music running on under the other tests
	DirAccess.remove_absolute(SETTINGS)


func test_the_addon_is_set_up_with_the_guitar_note() -> void:
	var sound: Node = get_tree().root.get_node_or_null(^"/root/Sound")
	assert_not_null(sound, "the Sound autoload is there")
	assert_true(bool(sound.call(&"is_active")), "with the kit's sample loaded")


## Godot's web "Sample" playback copies the whole note into a fresh buffer for every sound, and
## iPhone Safari reloads the page after a few minutes of that (godotengine/godot#116750). The
## web build mixes in "Stream" mode instead, like every other platform.
func test_the_web_build_mixes_its_own_audio() -> void:
	assert_eq(ProjectSettings.get_setting("audio/general/default_playback_type.web"), 0, "Stream on the web")


func test_every_sound_is_well_formed_and_plays() -> void:
	assert_gt(GameSounds.names().size(), 40, "the book is loaded")
	for sound_name: StringName in GameSounds.names():
		assert_eq(GameSounds.book().problem(String(sound_name)), "", "%s is well formed" % sound_name)
		GameSounds.play(sound_name)
		assert_eq(GameSounds.last_played, sound_name, "%s plays" % sound_name)
	assert_true(_voices_playing() > 0, "and they sound")


func test_the_book_spots_a_broken_sound() -> void:
	var book := SoundBook.new()
	book.sounds = {"short": {"steps": [["note", 0.0, 60]]}, "odd": {"steps": [["hum", 0.0]]}}
	assert_string_contains(book.problem("short"), "takes 5 values")
	assert_string_contains(book.problem("odd"), "unknown step")
	assert_string_contains(book.problem("missing"), "not a sound")


func test_every_sound_says_when_it_plays() -> void:
	for sound_name: StringName in GameSounds.names():
		var when: String = str((GameSounds.book().sounds[String(sound_name)] as Dictionary).get("when", ""))
		assert_gt(when.length(), 10, "%s has a line for the sound board" % sound_name)


## Every sound the code asks for by name (`GameSounds.play(&"name")`, `buzz(ms, &"name")`) is in
## the book: a typo would otherwise just be silent.
func test_every_sound_the_code_names_exists() -> void:
	var named: RegEx = RegEx.create_from_string("&\"([a-z_]+)\"")
	var found: int = 0
	for path: String in _scripts("res://scenes"):
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if not (line.contains("GameSounds.play") or line.contains("buzz(")):
				continue
			for hit: RegExMatch in named.search_all(line):
				found += 1
				assert_has(GameSounds.names(), StringName(hit.get_string(1)), "%s names %s" % [path, hit.get_string(1)])
	assert_gt(found, 30, "the scan found the game's sound calls")


func test_statuses_that_sound_have_a_sound() -> void:
	for status: StringName in [Status.BURNING, Status.CHILLED, Status.ROOTED, Status.STUNNED]:
		assert_has(GameSounds.names(), GameSounds.status_sound(status), "%s" % status)
	assert_eq(GameSounds.status_sound(Status.TAUNTED), &"", "a taunt has its cast sound instead")


func test_every_spell_look_has_a_cast_sound() -> void:
	for style: int in SpellFx.Style.values():
		var sound_name: StringName = GameSounds.cast_sound(style as SpellFx.Style)
		assert_has(GameSounds.names(), sound_name, "%s has one" % SpellFx.Style.keys()[style])


func test_with_sound_off_nothing_plays() -> void:
	GameSounds.play(&"click")
	assert_eq(GameSounds.last_played, &"click", "a sound plays")
	GameSounds.configure(_feel(false, true))
	GameSounds.play(&"deny")
	assert_eq(GameSounds.last_played, &"click", "but not with sound off")


func test_music_follows_its_setting() -> void:
	assert_true(GameSounds.music_playing(), "music plays when on")
	await wait_process_frames(2)
	assert_not_null(get_tree().root.get_node_or_null(^"LayeredMusic"), "from a player under the root")
	GameSounds.configure(_feel(true, false))
	assert_false(GameSounds.music_playing(), "and stops when turned off")


func test_the_theme_is_well_formed_in_key_and_in_bars() -> void:
	var theme: MusicTheme = GameSounds.THEME
	assert_gt(theme.layers.size(), 4, "the theme has its layers")
	for layer_name: String in theme.layers:
		assert_eq(theme.problem(layer_name), "", "%s is well formed" % layer_name)
		var steps: PackedInt32Array = MusicTheme.parse(str((theme.layers[layer_name] as Dictionary)["track"]))
		assert_eq(steps.size() % 8, 0, "%s is whole bars of eighths" % layer_name)
		for note: int in steps:
			if note >= 0:
				assert_has(THEME_KEY, note % 12, "%s: note %d is in key" % [layer_name, note])
				assert_between(note, 33, 80, "%s: note %d is in a range the sample plays well" % [layer_name, note])
	for mood: StringName in MusicTheme.MOODS:
		var playing: int = 0
		for layer: Dictionary in theme.layers.values():
			playing += 1 if (layer.get("moods", []) as Array).has(String(mood)) else 0
		assert_gt(playing, 0, "something plays in %s" % mood)


func test_the_theme_spots_a_broken_layer() -> void:
	var theme := MusicTheme.new()
	theme.layers = {"bad": {"track": "D4 . H4 -"}, "moody": {"track": "D4", "moods": ["sleepy"]}}
	assert_string_contains(theme.problem("bad"), "bad note at step 2")
	assert_string_contains(theme.problem("moody"), "unknown mood")
	assert_string_contains(theme.problem("none"), "not a layer")
	assert_eq(MusicTheme.note_number("Bb3"), 58)
	assert_eq(MusicTheme.note_number("F#2"), 42)
	assert_eq(MusicTheme.note_number("C4"), 60)


func test_layers_fade_in_and_out_with_the_mood() -> void:
	var music: LayeredMusic = autofree(LayeredMusic.new())
	music.set_mood(&"calm", false)
	music.play(GameSounds.THEME)
	assert_eq(music.gains()["pulse"], 0.0, "calm: the pulse plays")
	assert_eq(music.gains()["bass"], LayeredMusic.OFF_DB, "but not the bass, from the first note")
	music.set_mood(&"heroes", false)
	music.fade(1.0)
	assert_almost_eq(music.gains()["march"], LayeredMusic.OFF_DB + LayeredMusic.FADE_DB_PER_SECOND, 0.01,
		"the heroes' march fades in")
	music.fade(5.0)
	assert_eq(music.gains()["march"], 0.0, "until it is full")
	assert_eq(music.gains()["glow"], LayeredMusic.OFF_DB, "and the calm arpeggio is gone")
	music.set_mood(&"plan", true)
	music.fade(5.0)
	assert_eq(music.mood(), &"danger")
	assert_eq(music.gains()["dread"], 0.0, "a wind-up pending: the dread plays")
	assert_eq(music.gains()["glow"], 0.0, "over your turn's layers")
	assert_eq(music.gains()["march"], LayeredMusic.OFF_DB)


func test_the_settings_file_keeps_sound_and_music() -> void:
	var book := HintBook.new(SETTINGS)
	book.set_setting(Feel.SOUND_KEY, false)
	var feel: Feel = Feel.from_settings(HintBook.new(SETTINGS))
	assert_false(feel.sound, "sound off is remembered")
	assert_true(feel.music, "music defaults to on")


func _feel(sound: bool, music: bool) -> Feel:
	var feel := Feel.new()
	feel.sound = sound
	feel.music = music
	return feel


func _scripts(dir: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			found.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		found.append_array(_scripts(dir.path_join(sub)))
	return found


func _voices_playing() -> int:
	var count: int = 0
	for voice: Node in get_tree().root.get_node(^"/root/Sound").get_children():
		if (voice as AudioStreamPlayer).playing:
			count += 1
	return count

