class_name TurnStrip
extends HBoxContainer
## The turn-order strip across the top: every living unit from the one acting now onwards, in
## its body colour, with its portrait (or its initial). The one acting has a gold border and
## gently pulses; a hero the player has tapped (inspected) has a steady cool-blue border. Tapping
## a chip reports its unit, so it works like tapping that unit on the board. A chevron between
## chips points the way the turns go. Chips are tap targets, so they are 48 px or more on a
## phone; five of them and their chevrons fill a phone's width, which is why the strip has a row
## of its own and the Resolve counter (`resolve_badge`) sits in the header row.

## A chip was tapped.
signal unit_tapped(unit_id: int)

const CHIP_SIZE: Vector2 = Vector2(94, 94)
const ACTING_RIM: Color = Color(1.0, 0.80, 0.36)
## The selection colour (the design's cool white-blue), as on the tapped hero's glow.
const SELECTED_RIM: Color = Color(0.70, 0.90, 1.0)
const VETERAN_STAR: Color = Color(1.0, 0.84, 0.30)
## How many rounds ahead the Resolve counter appears (the design: from round 5).
## TODO(review): part of the provisional Resolve rule; see DECISIONS_TO_REVIEW.md.
const RESOLVE_WARNING: int = 2
const PULSE_GLOW: float = 0.3
const CHEVRON: String = "\u203a"
const CHEVRON_COLOR: Color = Color(0.62, 0.6, 0.72)

## The unit shown as acting, and the one shown as selected (-1: none). Read by traces.
var acting_id: int = -1
var selected_id: int = -1

var _acting: Control
var _time: float = 0.0
var _chips: Dictionary[int, Button] = {}
var _colors: Dictionary[int, Color] = {}


## Redraws the strip for `state`, starting from `acting` (whose turn is playing out on screen,
## which during hero turns runs behind the state). The boss is "You"; heroes show a portrait,
## or their first letter without one.
func show_order(state: BattleState, boss_id: int, acting: int) -> void:
	for child: Node in get_children():
		remove_child(child)  # out now, so the new chips get their names (Turn_<id>) and not a variant
		child.queue_free()
	_chips.clear()
	_acting = null
	acting_id = acting
	var order: Array[int] = state.turn_order
	if order.is_empty():
		return
	var start: int = maxi(0, order.find(acting))
	for offset: int in order.size():
		var unit: UnitState = state.unit(order[(start + offset) % order.size()])
		if unit.is_alive():
			if not _chips.is_empty():
				add_child(_chevron())
			var chip: Button = _chip(unit, unit.id == boss_id)
			add_child(chip)
			_chips[unit.id] = chip
			_colors[unit.id] = unit.def.color
			_restyle(unit.id)


## Marks `unit_id`'s chip as selected (-1 for none), unmarking the last.
func set_selected(unit_id: int) -> void:
	var before: int = selected_id
	selected_id = unit_id
	_restyle(before)
	_restyle(unit_id)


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


## The Resolve counter's badge (BattleHud puts it in the header row and sets its text from
## `resolve_text`).
static func resolve_badge() -> Label:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.55, 0.10, 0.08)
	style.set_corner_radius_all(12)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	style.anti_aliasing = true
	var badge := Label.new()
	badge.name = "Resolve"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override(&"normal", style)
	badge.add_theme_font_size_override(&"font_size", 22)
	badge.visible = false
	return badge


func _chip(unit: UnitState, is_boss: bool) -> Button:
	var chip := Button.new()
	chip.name = "Turn_%d" % unit.id
	chip.custom_minimum_size = CHIP_SIZE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.focus_mode = Control.FOCUS_NONE
	chip.pressed.connect(func() -> void: unit_tapped.emit(unit.id))
	var label := Label.new()
	label.text = "You" if is_boss else unit.def.display_name.left(1)
	if unit.def.trait_name != "":
		label.text += "*"
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portrait.offset_left = 3
		portrait.offset_top = 3
		portrait.offset_right = -3
		portrait.offset_bottom = -3
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(portrait)
		label.visible = false
		if unit.def.trait_name != "":
			chip.add_child(_star())
	return chip


## The "then" between two chips.
func _chevron() -> Label:
	var chevron := Label.new()
	chevron.text = CHEVRON
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chevron.add_theme_font_size_override("font_size", 44)
	chevron.add_theme_color_override("font_color", CHEVRON_COLOR)
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return chevron


## The veteran's mark in a chip's top-right corner (the "*" a lettered chip has).
func _star() -> Label:
	var star := Label.new()
	star.text = "\u2605"
	star.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	star.offset_left = -20
	star.offset_top = -4
	star.add_theme_font_size_override("font_size", 18)
	star.add_theme_color_override("font_color", VETERAN_STAR)
	star.add_theme_color_override("font_outline_color", Color.BLACK)
	star.add_theme_constant_override("outline_size", 5)
	return star


## Dresses `unit_id`'s chip for whether it acts and whether it is selected.
func _restyle(unit_id: int) -> void:
	var chip: Button = _chips.get(unit_id)
	if not is_instance_valid(chip):
		return
	var acting: bool = unit_id == acting_id
	var selected: bool = unit_id == selected_id
	var color: Color = _colors[unit_id]
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.35)
	style.set_corner_radius_all(12)
	style.set_border_width_all(3 if acting or selected else 2)
	style.border_color = color.lightened(0.15)
	style.anti_aliasing = true
	if selected:
		style.border_color = SELECTED_RIM
		style.shadow_color = Color(SELECTED_RIM, 0.5)
		style.shadow_size = 6
	if acting:  # gold wins: the acting rim is never in doubt
		style.border_color = ACTING_RIM
		style.shadow_color = Color(ACTING_RIM, 0.45)
		style.shadow_size = 8
	if acting and selected:
		style.set_border_width_all(4)
		style.shadow_color = Color(SELECTED_RIM, 0.6)
	for slot: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		chip.add_theme_stylebox_override(slot, style)
	chip.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	if acting:
		_acting = chip
	else:
		chip.self_modulate = Color.WHITE


## Each chip's text (its first child is always its label), for traces.
func chip_texts() -> Array:
	var texts: Array = []
	for chip: Button in _chips.values():
		texts.append((chip.get_child(0) as Label).text)
	return texts
