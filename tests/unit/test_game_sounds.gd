extends GutTest
## The game's sounds (GameSounds over the one_note addon): every name plays, every spell look
## has a cast sound, and the player's Sound and Music settings are obeyed.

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
	var music: Node = get_tree().root.get_node(^"/root/Music")
	assert_true(bool(music.call(&"is_playing")), "music plays when on")
	GameSounds.configure(_feel(true, false))
	assert_false(bool(music.call(&"is_playing")), "and stops when turned off")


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

