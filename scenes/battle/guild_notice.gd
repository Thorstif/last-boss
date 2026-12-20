class_name GuildNotice
extends Control
## The Adventurers' Guild notice shown before each fight: which party is coming, what each
## hero does, and a line of the Guild's flavour. One tap on "Begin" closes it.

signal closed

var _title: Label
var _body: Label


func _ready() -> void:
	name = "GuildNotice"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.8)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 0)
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	card.add_child(column)
	var guild := Label.new()
	guild.text = "ADVENTURERS' GUILD  ·  NOTICE"
	guild.theme_type_variation = &"MutedLabel"
	guild.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(guild)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	_title.add_theme_font_size_override("font_size", 36)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	_body = Label.new()
	_body.name = "NoticeText"
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 24)
	column.add_child(_body)
	var begin := Button.new()
	begin.name = "NoticeButton"
	begin.text = "Begin"
	begin.theme_type_variation = &"AccentButton"
	begin.custom_minimum_size = Vector2(0, 100)
	begin.add_theme_font_size_override("font_size", 30)
	begin.pressed.connect(_on_begin)
	column.add_child(begin)
	visible = false


func open(title: String, body: String) -> void:
	_title.text = title
	_body.text = body
	visible = true
	GameSounds.play(&"notice")
	GameSounds.set_mood(&"calm")


func text() -> String:
	return "%s\n%s" % [_title.text, _body.text] if visible else ""


func _on_begin() -> void:
	visible = false
	closed.emit()
