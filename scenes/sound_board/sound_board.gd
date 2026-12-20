class_name SoundBoard
extends Control
## A listening screen for judging the game's sounds one at a time: a row for every sound in the
## book (data/sounds.tres), grouped, each a play button and a line on when the game plays it.
## Sounds play whatever the Sound setting says. Reached from the title's Sound test button, so it
## works in the web build on a phone, where the sounds matter most. Run from the editor or a
## desktop build, Reload picks up edits to the book without a restart.

signal closed

const BG: Color = Color(0.07, 0.05, 0.11)
const NOTE_COLOR: Color = Color(0.78, 0.74, 0.9)
const WHEN_COLOR: Color = Color(0.72, 0.7, 0.78)
## Width of a sound's play button; its description takes the rest of the row.
const PLAY_WIDTH: float = 172.0
## Rows side by side once each can be this wide.
const ROW_WIDTH: float = 560.0
## The line at the top saying what just played always takes this many lines' room.
const STATUS_LINES: int = 2
## The music's moods, as rows above the sounds: mood -> button text, and when the game is in it.
const MOODS: Dictionary[StringName, Array] = {
	&"calm": ["Calm", "Title, Guild notice, upgrades, run summary: pulse and melody only."],
	&"plan": ["Your turn", "Adds the bass heartbeat and a high, slow arpeggio."],
	&"heroes": ["Heroes' turn", "The arpeggio gives way to a marching low part."],
	&"danger": ["Wind-up", "A hero's wind-up is pending: a rubbing semitone over your turn's layers."],
}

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
	bar.add_child(_button("BackButton", "Back", _close))
	_music = _button("MusicButton", "", _toggle_music)
	bar.add_child(_music)
	if not OS.has_feature("web"):  # a web build cannot see edits on disk
		bar.add_child(_button("ReloadButton", "Reload", _reload))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", NOTE_COLOR)
	_status.add_theme_font_size_override("font_size", 18)
	_status.text = "Tap a sound to hear it on its own. The Sound setting is ignored here."
	_status.max_lines_visible = STATUS_LINES  # a longer line is cut short, so the list never moves
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rows.add_child(_status)
	_status.custom_minimum_size.y = _status.get_line_height() * STATUS_LINES \
		+ _status.get_theme_constant(&"line_spacing") * (STATUS_LINES - 1)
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
		"last_played": String(GameSounds.last_played), "music": _music_playing(),
		"mood": String(GameSounds.music_mood())}


func _exit_tree() -> void:
	GameSounds.reloaded = null  # back to the shipped book, and no resource held at exit


func _fill() -> void:
	for child: Node in _list.get_children():
		child.queue_free()
	var grid: GridContainer = _group("Music")
	for mood: StringName in MOODS:
		grid.add_child(_row("Music_%s" % mood, str(MOODS[mood][0]), str(MOODS[mood][1]), _play_mood.bind(mood)))
	grid = null
	var group: String = ""
	for sound_name: StringName in GameSounds.names():
		var sound: Dictionary = GameSounds.book().sounds[String(sound_name)]
		if grid == null or str(sound.get("group", "")) != group:
			group = str(sound.get("group", ""))
			grid = _group(group)
		grid.add_child(_row("Sound_%s" % sound_name, String(sound_name), str(sound.get("when", "")),
			_play.bind(sound_name)))
	_fit_columns()


## A heading, and the grid its rows go in.
func _group(title: String) -> GridContainer:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 22)
	_list.add_child(heading)
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 8)
	_list.add_child(grid)
	return grid


## A play button, and when the game plays it.
func _row(node_name: String, text: String, when: String, action: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Row_" + node_name
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	var button: Button = _button(node_name, text, action)
	button.custom_minimum_size.x = PLAY_WIDTH
	button.clip_text = true
	button.set_meta(ButtonFx.OWN_MOTION, true)  # no press click over the sound being judged
	row.add_child(button)
	var label := Label.new()
	label.name = "When"
	label.text = when
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", WHEN_COLOR)
	label.add_theme_font_size_override("font_size", 17)
	row.add_child(label)
	return row


## One column of rows on a phone held upright, more where there is room.
func _fit_columns() -> void:
	var columns: int = clampi(int(size.x / ROW_WIDTH), 1, 3)
	for child: Node in _list.get_children():
		if child is GridContainer:
			(child as GridContainer).columns = columns


func _play(sound_name: StringName) -> void:
	GameSounds.audition(sound_name)
	var sound: Dictionary = GameSounds.book().sounds.get(String(sound_name), {})
	_status.text = "%s: %s (%d steps, volume %+.1f dB, jitter %.1f)" % [sound_name, sound.get("when", ""),
		(sound.get("steps", []) as Array).size(), float(sound.get("volume", 0.0)), float(sound.get("jitter", 0.0))]


func _play_mood(mood: StringName) -> void:
	GameSounds.set_mood(&"plan" if mood == &"danger" else mood, mood == &"danger")
	GameSounds.set_music(true)
	_refresh_music()
	_status.text = "Music: %s. Layers fade over a second or two. %s" % [MOODS[mood][0], MOODS[mood][1]]


func _toggle_music() -> void:
	GameSounds.set_music(not _music_playing())
	_refresh_music()


func _refresh_music() -> void:
	_music.text = "Stop music" if _music_playing() else "Play music"


func _music_playing() -> bool:
	return GameSounds.music_playing()


## Back to the title, and the music as the player's setting has it.
func _close() -> void:
	GameSounds.set_mood(&"calm")
	GameSounds.set_music(GameSounds.music_on)
	closed.emit()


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
