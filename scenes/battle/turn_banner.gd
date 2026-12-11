class_name TurnBanner
extends Control
## "Your turn" / "Heroes' turn": a strip that slides in over the board, holds a moment and
## fades. Callouts ("Double kill!") and the fight's result ("Victory!") use the same strip, but
## are stamped down instead, in their own colour, and stay longer. It never takes input, so a
## tap during it still reaches the board.

const HOLD_SECONDS: float = 0.75
const SLIDE: float = 60.0
const STAMP_HOLD_SECONDS: float = 1.3

var _strip: CenterContainer
var _panel: PanelContainer
var _label: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A band across the upper board: the banner centres in it and the band slides, so the
	# container's own centring is never fought.
	_strip = CenterContainer.new()
	_strip.anchor_right = 1.0
	_strip.anchor_top = 0.27
	_strip.anchor_bottom = 0.37
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_strip)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"HintPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_panel)
	_label = Label.new()
	_label.theme_type_variation = &"TitleLabel"
	_label.add_theme_font_size_override("font_size", 46)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(360, 0)
	_panel.add_child(_label)
	_strip.resized.connect(func() -> void: _panel.pivot_offset = _panel.size * 0.5)
	visible = false


## Slides `text` in, holds it and fades it out.
func show_text(text_shown: String) -> void:
	_start(text_shown, Color.TRANSPARENT)
	_strip.position.x = -SLIDE
	_tween.tween_property(self, "modulate:a", 1.0, 0.16)
	_tween.parallel().tween_property(_strip, "position:x", 0.0, 0.22) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(self, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(func() -> void: visible = false)


## Stamps `text_shown` down in `color`: it lands big, settles, holds longer, then fades.
## `stay`: keep it up until the next banner (the fight's result).
func stamp(text_shown: String, color: Color, stay: bool = false) -> void:
	_start(text_shown, color)
	_strip.position.x = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * 1.7
	_tween.tween_property(self, "modulate:a", 1.0, 0.08)
	_tween.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.26) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if stay:
		return
	_tween.tween_interval(STAMP_HOLD_SECONDS)
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(func() -> void: visible = false)


## Takes the banner down at once.
func hide_now() -> void:
	if _tween != null:
		_tween.kill()
	visible = false


## The banner showing right now, or "".
func text() -> String:
	return _label.text if visible else ""


## `color`: transparent for the theme's title colour.
func _start(text_shown: String, color: Color) -> void:
	_label.text = text_shown
	if color.a > 0.0:
		_label.add_theme_color_override("font_color", color)
	else:
		_label.remove_theme_color_override("font_color")  # the theme's own title colour
	visible = true
	if _tween != null:
		_tween.kill()
	modulate.a = 0.0
	_panel.scale = Vector2.ONE
	_tween = create_tween()

