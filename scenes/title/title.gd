class_name Title
extends Control
## The title screen. Its tap is also what browsers need before they allow audio. With a saved run
## the first button continues it; a new run is always one tap away. Toggles under them turn
## screen shake and vibration off for players who prefer it (vibration only where the device can),
## and sound and music. Under them, Sound test opens the sound board: every sound, played alone.

signal new_run_pressed
signal continue_pressed
## Sound test was tapped: open the sound board.
signal sound_board_requested

## Where the game's settings live (shared with the battle's HintBook).
var settings_path: String = "user://settings.json"

var _shake_toggle: Button
var _vibration_toggle: Button
var _sound_toggle: Button
var _music_toggle: Button
var _sound_test: Button

@onready var _start: Button = %StartButton
@onready var _continue: Button = %ContinueButton
@onready var _version: Label = %VersionLabel


func _ready() -> void:
	_start.pressed.connect(func() -> void: new_run_pressed.emit())
	_continue.pressed.connect(func() -> void: continue_pressed.emit())
	_version.text = "build %s" % BuildInfo.version()
	_shake_toggle = _toggle("ShakeToggle", Feel.SHAKE_KEY)
	_vibration_toggle = _toggle("VibrationToggle", Feel.VIBRATION_KEY)
	_vibration_toggle.visible = Feel.can_vibrate()
	_sound_toggle = _toggle("SoundToggle", Feel.SOUND_KEY)
	_music_toggle = _toggle("MusicToggle", Feel.MUSIC_KEY)
	_sound_test = _toggle("SoundTestButton", "")
	_sound_test.text = "Sound test"
	for row: Array in [[_shake_toggle, _vibration_toggle], [_sound_toggle, _music_toggle], [_sound_test]]:
		var toggles := HBoxContainer.new()
		toggles.alignment = BoxContainer.ALIGNMENT_CENTER
		toggles.add_theme_constant_override("separation", 12)
		for button: Button in row:
			toggles.add_child(button)
		_version.add_sibling(toggles)
		_version.get_parent().move_child(toggles, _version.get_index())
	_refresh_toggles()


## `saved_fight` is the fight a saved run would continue from (1-based), or 0 for none.
func setup(saved_fight: int) -> void:
	_continue.visible = saved_fight > 0
	_continue.text = "Continue: fight %d" % saved_fight
	_start.text = "New run" if saved_fight > 0 else "Tap to start"


## What scenario traces record.
func debug_state() -> Dictionary:
	var feel: Feel = Feel.from_settings(HintBook.new(settings_path))
	return {"screen": "title", "continue": _continue.visible, "start_text": _start.text,
		"shake": feel.shake, "vibration": feel.vibration, "vibration_toggle": _vibration_toggle.visible,
		"sound": feel.sound, "music": feel.music}


## Uses another settings file (tests), and shows what it holds.
func use_settings(path: String) -> void:
	settings_path = path
	_refresh_toggles()


## A settings button flipping `key`, or with no key the Sound test button.
func _toggle(node_name: String, key: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.custom_minimum_size = Vector2(0, 64)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 22)
	if key == "":
		button.pressed.connect(func() -> void: sound_board_requested.emit())
		return button
	button.pressed.connect(func() -> void:
		var book := HintBook.new(settings_path)
		book.set_setting(key, not bool(book.setting(key, true)))
		GameSounds.configure(Feel.from_settings(book))  # a tap: browsers allow audio now
		_refresh_toggles())
	return button


func _refresh_toggles() -> void:
	if _shake_toggle == null:
		return
	var feel: Feel = Feel.from_settings(HintBook.new(settings_path))
	_shake_toggle.text = "Screen shake: %s" % ("On" if feel.shake else "Off")
	_vibration_toggle.text = "Vibration: %s" % ("On" if feel.vibration else "Off")
	_sound_toggle.text = "Sound: %s" % ("On" if feel.sound else "Off")
	_music_toggle.text = "Music: %s" % ("On" if feel.music else "Off")
