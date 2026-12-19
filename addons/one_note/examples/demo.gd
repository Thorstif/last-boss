extends Control
## Test bench: one button per registered Sfx, music on/off, and a babbler.

const THEME: Song = preload("res://addons/one_note/examples/assassin_theme.tres")
const GameSounds := preload("res://addons/one_note/examples/game_sounds_example.gd")

@onready var _sfx_grid: GridContainer = %SfxGrid
@onready var _play_music: Button = %PlayMusic
@onready var _stop_music: Button = %StopMusic
@onready var _babble: Button = %Babble
@onready var _line: LineEdit = %Line
@onready var _babbler: Babbler = %Babbler


func _ready() -> void:
	add_child(GameSounds.new())  # registers the example sounds, as a game's own autoload would
	var names := Sfx.names()
	names.sort()
	for sfx_name in names:
		var b := Button.new()
		b.text = sfx_name
		b.custom_minimum_size = Vector2(120, 40)
		b.pressed.connect(Sfx.play.bind(sfx_name))
		_sfx_grid.add_child(b)
	_play_music.pressed.connect(Music.play.bind(THEME))
	_stop_music.pressed.connect(Music.stop)
	_babble.pressed.connect(_on_babble)
	_line.text_submitted.connect(_on_babble.unbind(1))


func _on_babble() -> void:
	_babbler.say(_line.text)
