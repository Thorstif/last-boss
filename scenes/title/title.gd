class_name Title
extends Control
## The title screen. Its tap is also what browsers need before they allow audio. With a saved run
## the first button continues it; a new run is always one tap away.

signal new_run_pressed
signal continue_pressed

@onready var _start: Button = %StartButton
@onready var _continue: Button = %ContinueButton
@onready var _version: Label = %VersionLabel


func _ready() -> void:
	_start.pressed.connect(func() -> void: new_run_pressed.emit())
	_continue.pressed.connect(func() -> void: continue_pressed.emit())
	_version.text = "build %s" % BuildInfo.version()


## `saved_fight` is the fight a saved run would continue from (1-based), or 0 for none.
func setup(saved_fight: int) -> void:
	_continue.visible = saved_fight > 0
	_continue.text = "Continue: fight %d" % saved_fight
	_start.text = "New run" if saved_fight > 0 else "Tap to start"


## What scenario traces record.
func debug_state() -> Dictionary:
	return {"screen": "title", "continue": _continue.visible, "start_text": _start.text}
