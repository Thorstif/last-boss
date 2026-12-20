class_name RunSummary
extends PanelContainer
## The card that closes a run, won or lost: how far it got, the upgrades taken, which hero class
## hurt the boss most (so the player knows what to kill first next time), and a button that copies
## the run log for a playtester to paste into a message. "New run" stays on the End turn button.

signal copy_pressed

## The card's right edge in portrait (BattleHud narrows it in landscape).
const ANCHOR_RIGHT: float = 0.94

var _text: Label
var _copy: Button


func _ready() -> void:
	# Across the middle of the screen, above the action bar; it grows down to fit its text.
	anchor_left = 0.06
	anchor_right = ANCHOR_RIGHT
	anchor_top = 0.22
	anchor_bottom = 0.22
	offset_left = 0.0
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 0.0
	grow_vertical = Control.GROW_DIRECTION_END
	# Its panel and button styles come from the game theme (data/ui/game_theme.tres).
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 20)
	add_child(rows)
	_text = Label.new()
	_text.name = "SummaryText"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 26)
	rows.add_child(_text)
	_copy = Button.new()
	_copy.name = "CopyLogButton"
	_copy.custom_minimum_size = Vector2(0, 90)
	_copy.add_theme_font_size_override("font_size", 26)
	_copy.pressed.connect(_on_copy)
	rows.add_child(_copy)
	visible = false


func show_run(text: String) -> void:
	_text.text = text
	_copy.text = "Copy run log"
	visible = true
	GameSounds.play(&"summary")
	GameSounds.set_mood(&"calm")


func text() -> String:
	return _text.text


func _on_copy() -> void:
	copy_pressed.emit()
	_copy.text = "Copied. Paste it into a message."
