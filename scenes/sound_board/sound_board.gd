class_name SoundBoard
extends Control
## A listening screen for tuning the game's sounds: a button for every sound in the book
## (data/sounds.tres), grouped, played whatever the Sound setting says. Reached by tapping the
## title's build stamp five times, so it works in the web build on a phone, where the sounds
## matter most. Run from the editor or a desktop build, Reload picks up edits to the book
## without a restart.

signal closed

const BG: Color = Color(0.07, 0.05, 0.11)
const NOTE_COLOR: Color = Color(0.78, 0.74, 0.9)

var _status: Label
var _music: Button
var _list: VBoxContainer


func _ready() -> void:
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	margin.add_child(rows)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	rows.add_child(bar)
	bar.add_child(_button("BackButton", "Back", func() -> void: closed.emit()))
	_music = _button("MusicButton", "", _toggle_music)
	bar.add_child(_music)
	if not OS.has_feature("web"):  # a web build cannot see edits on disk
		bar.add_child(_button("ReloadButton", "Reload", _reload))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", NOTE_COLOR)
	_status.add_theme_font_size_override("font_size", 18)
	_status.text = "Tap a sound to hear it. The Sound setting is ignored here."
	rows.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_fill()
	_refresh_music()
	resized.connect(_fit_columns)


## What scenario traces record.
func debug_state() -> Dictionary:
	return {"screen": "sound_board", "sounds": GameSounds.names().size(),
		"last_played": String(GameSounds.last_played), "music": _music_playing()}


func _exit_tree() -> void:
	GameSounds.reloaded = null  # back to the shipped book, and no resource held at exit


func _fill() -> void:
	for child: Node in _list.get_children():
		child.queue_free()
	var grid: GridContainer = null
	var group: String = ""
	for sound_name: StringName in GameSounds.names():
		var sound: Dictionary = GameSounds.book().sounds[String(sound_name)]
		if grid == null or str(sound.get("group", "")) != group:
			group = str(sound.get("group", ""))
			var heading := Label.new()
			heading.text = group
			heading.add_theme_font_size_override("font_size", 22)
			_list.add_child(heading)
			grid = GridContainer.new()
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			_list.add_child(grid)
		var button: Button = _button("Sound_%s" % sound_name, String(sound_name), _play.bind(sound_name))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_meta(ButtonFx.OWN_MOTION, true)  # no press click over the sound being judged
		grid.add_child(button)
	_fit_columns()


## Two columns on a phone held upright, more where there is room.
func _fit_columns() -> void:
	var columns: int = clampi(int(size.x / 190.0), 2, 6)
	for child: Node in _list.get_children():
		if child is GridContainer:
			(child as GridContainer).columns = columns


func _play(sound_name: StringName) -> void:
	GameSounds.audition(sound_name)
	var sound: Dictionary = GameSounds.book().sounds.get(String(sound_name), {})
	_status.text = "%s: %d steps, volume %+.1f dB, jitter %.1f" % [sound_name, (sound.get("steps", []) as Array).size(),
		float(sound.get("volume", 0.0)), float(sound.get("jitter", 0.0))]


func _toggle_music() -> void:
	GameSounds.set_music(not _music_playing())
	_refresh_music()


func _refresh_music() -> void:
	_music.text = "Stop music" if _music_playing() else "Play music"


func _music_playing() -> bool:
	var music: Node = get_tree().root.get_node_or_null(^"/root/Music")
	return music != null and bool(music.call(&"is_playing"))


func _reload() -> void:
	GameSounds.reloaded = ResourceLoader.load(GameSounds.BOOK_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as SoundBook
	_fill()
	_status.text = "Reloaded %d sounds from %s." % [GameSounds.names().size(), GameSounds.BOOK_PATH]


func _button(node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, 56)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	return button
