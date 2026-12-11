class_name TurnStrip
extends HBoxContainer
## The turn-order strip across the top: every living unit from the one acting now onwards, in
## its body colour. The one acting has a gold border and gently pulses. Display only; it takes
## no taps.

const CHIP_SIZE: Vector2 = Vector2(56, 48)
const ACTING_RIM: Color = Color(1.0, 0.80, 0.36)
## How many rounds ahead the Resolve counter appears (the design: from round 5).
## TODO(review): part of the provisional Resolve rule; see DECISIONS_TO_REVIEW.md.
const RESOLVE_WARNING: int = 2
const PULSE_GLOW: float = 0.3

var _acting: Control
var _time: float = 0.0


## Redraws the strip for `state`. The boss is "You"; heroes show their first letter.
func show_order(state: BattleState, boss_id: int) -> void:
	for child: Node in get_children():
		child.queue_free()
	var order: Array[int] = state.turn_order
	if order.is_empty():
		return
	var start: int = maxi(0, order.find(state.active().id))
	for offset: int in order.size():
		var unit: UnitState = state.unit(order[(start + offset) % order.size()])
		if unit.is_alive():
			var chip: PanelContainer = _chip(unit, unit.id == boss_id, offset == 0)
			add_child(chip)
			if offset == 0:
				_acting = chip
	var warning: String = resolve_text(state)
	if warning != "":
		add_child(_resolve_chip(warning))


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_acting):
		_acting.self_modulate = Color.WHITE * (1.0 + PULSE_GLOW * (0.5 + 0.5 * sin(_time * 4.0)))


## The Resolve counter: shown from two rounds before it starts, then how strong it is.
static func resolve_text(state: BattleState) -> String:
	var bonus: int = Combat.resolve_bonus(state)
	if bonus > 0:
		return "Resolve +%d" % bonus
	var rounds_left: int = Combat.RESOLVE_ROUND - state.round_number
	return "Resolve in %d" % rounds_left if rounds_left <= RESOLVE_WARNING else ""


func _resolve_chip(text: String) -> PanelContainer:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.55, 0.10, 0.08)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(8)
	style.anti_aliasing = true
	var chip := PanelContainer.new()
	chip.name = "Resolve"
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	chip.add_child(label)
	return chip


func _chip(unit: UnitState, is_boss: bool, acting: bool) -> PanelContainer:
	var style := StyleBoxFlat.new()
	style.bg_color = unit.def.color.darkened(0.35)
	style.set_corner_radius_all(12)
	style.set_border_width_all(3 if acting else 2)
	style.border_color = ACTING_RIM if acting else unit.def.color.lightened(0.15)
	style.anti_aliasing = true
	if acting:
		style.shadow_color = Color(ACTING_RIM, 0.45)
		style.shadow_size = 8
	var chip := PanelContainer.new()
	chip.name = "Turn_%d" % unit.id
	chip.custom_minimum_size = CHIP_SIZE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = "You" if is_boss else unit.def.display_name.left(1)
	if unit.def.trait_name != "":
		label.text += "*"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	chip.add_child(label)
	if unit.def.portrait != null:
		# A portrait replaces the letter; the label stays (hidden) so traces still name the chip.
		var portrait := TextureRect.new()
		portrait.texture = unit.def.portrait
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(portrait)
		label.visible = false
	return chip


## Each chip's text (its first child is always its label), for traces.
func chip_texts() -> Array:
	var texts: Array = []
	for chip: Node in get_children():
		if not chip.is_queued_for_deletion():
			texts.append((chip.get_child(0) as Label).text)
	return texts
