class_name Subtitle
extends Control
## Who said what, as a subtitle off the board: just above the spell bar on a phone, under the
## spell buttons in landscape. A hero's last words, the Archmage's rare remark. Never over the
## throne, so it hides no unit, and it reads at any size. A newer line replaces the one showing. It never takes input.

const HOLD_SECONDS: float = 2.2
## Lines from the boss in its own colour, heroes' in plain white.
const BOSS_COLOR: Color = Color(0.82, 0.68, 1.0)
const HERO_COLOR: Color = Color(0.95, 0.93, 0.88)

var _strip: VBoxContainer
var _label: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A band ending just above the spell bar; the line sits at its bottom and grows upwards.
	_strip = VBoxContainer.new()
	_strip.alignment = BoxContainer.ALIGNMENT_END
	_strip.anchor_right = 1.0
	_strip.anchor_top = 1.0
	_strip.anchor_bottom = 1.0
	_strip.offset_left = 24.0
	_strip.offset_right = -24.0
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_strip)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"HintPanel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 26)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(600, 0)
	panel.add_child(_label)
	place(0.0, 24.0, 600.0)
	visible = false


## Where the line goes: from `left` (a share of the screen's width) to the right edge of this
## control, its bottom edge `margin` canvas units up from the screen's bottom, wrapping at `width`.
func place(left: float, margin: float, width: float) -> void:
	_strip.anchor_left = left
	_strip.offset_bottom = -margin
	_strip.offset_top = -margin - 260.0
	_label.custom_minimum_size.x = width


## Shows `line` said by `speaker` ("Brannoc the Knight"), then fades it.
func say(speaker: String, line: String, boss: bool) -> void:
	_label.text = "%s: “%s”" % [speaker, line]
	_label.add_theme_color_override("font_color", BOSS_COLOR if boss else HERO_COLOR)
	visible = true
	if _tween != null:
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(self, "modulate:a", 0.0, 0.35)
	_tween.tween_callback(func() -> void: visible = false)


func hide_now() -> void:
	if _tween != null:
		_tween.kill()
	visible = false


## The line showing right now, or "".
func text() -> String:
	return _label.text if visible else ""
