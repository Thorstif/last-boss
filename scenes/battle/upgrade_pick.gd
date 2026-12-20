class_name UpgradePick
extends Control
## The upgrade pick after a win: three cards over a dimmed board. Each card shows the spell it
## changes (icon), the name, which build it belongs to, its one-line effect and the numbers it
## changes, before and after. A tap selects a card and a second tap on it takes it, so a stray
## tap never commits. The cards deal in one after another, and the selected one lifts.

signal chosen(upgrade: UpgradeDef)

const CARD_HEIGHT: float = 250.0
const ICON_SIZE: float = 96.0
## The cards' width: the phone's width less its margins, and no wider on a desktop.
const COLUMN_WIDTH: float = 640.0
const NUMBERS_COLOR: Color = Color(0.62, 0.86, 1.0)
const DEAL_STAGGER: float = 0.09
const LIFT: float = 1.04

var _offer: Array[UpgradeDef] = []
var _selected: StringName = &""
var _cards: Dictionary[StringName, Button] = {}
var _icons: Dictionary[StringName, TextureRect] = {}
var _heading: Label
var _footer: Label
var _list: VBoxContainer


func _ready() -> void:
	name = "UpgradePick"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 22)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(column)
	var title := Label.new()
	title.text = "Choose an upgrade"
	title.theme_type_variation = &"HeaderLabel"
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_heading = Label.new()
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_heading)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 18)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_list)
	_footer = Label.new()
	_footer.theme_type_variation = &"MutedLabel"
	_footer.add_theme_font_size_override("font_size", 22)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_footer)
	visible = false


## `base`: the boss's data without upgrades; `owned`: what the run already has, so the numbers
## and the build counts start from where the run stands.
func show_offer(
		offer: Array[UpgradeDef], base: UnitDef, owned: Array[UpgradeDef], heading: String,
		icons: UiIcons) -> void:
	close()
	GameSounds.play(&"offer")
	GameSounds.set_mood(&"calm")
	_offer = offer
	_heading.text = heading
	for upgrade: UpgradeDef in offer:
		var card: Button = _card(upgrade, base, owned, icons)
		_list.add_child(card)
		_cards[upgrade.id] = card
	_refresh()
	visible = not offer.is_empty()
	_deal()


func close() -> void:
	for card: Button in _cards.values():
		card.queue_free()
	_cards.clear()
	_icons.clear()
	_offer = []
	_selected = &""
	visible = false


func selected() -> StringName:
	return _selected


## The picture on `upgrade_id`'s card and where it is on screen, for the take animation:
## {"texture", "rect"}, or empty.
func card_icon_at(upgrade_id: StringName) -> Dictionary:
	var icon: TextureRect = _icons.get(upgrade_id)
	if icon == null or icon.texture == null:
		return {}
	return {"texture": icon.texture, "rect": icon.get_global_rect()}


func _on_card_pressed(upgrade: UpgradeDef) -> void:
	if _selected == upgrade.id:
		GameSounds.play(&"upgrade")
		chosen.emit(upgrade)
		return
	GameSounds.play(&"click")  # the cards move on their own, so ButtonFx leaves them be
	_selected = upgrade.id
	_refresh()


## The cards come in one after another: each fades in and springs up to size.
func _deal() -> void:
	var order: int = 0
	for card: Button in _cards.values():
		card.modulate.a = 0.0
		card.scale = Vector2.ONE * 0.9
		var tween: Tween = card.create_tween().set_parallel()
		tween.tween_property(card, "modulate:a", 1.0, 0.18).set_delay(order * DEAL_STAGGER)
		tween.tween_property(card, "scale", Vector2.ONE, 0.3).set_delay(order * DEAL_STAGGER) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		order += 1


func _refresh() -> void:
	for id: StringName in _cards:
		var card: Button = _cards[id]
		card.theme_type_variation = &"ArmedButton" if id == _selected else &""
		if card.modulate.a >= 1.0:  # not while dealing in
			var lift: Tween = card.create_tween()
			lift.tween_property(card, "scale", Vector2.ONE * (LIFT if id == _selected else 1.0), 0.14) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if _selected == &"":
		_footer.text = "Tap a card to look at it, tap it again to take it."
	else:
		for upgrade: UpgradeDef in _offer:
			if upgrade.id == _selected:
				_footer.text = "Tap %s again to take it." % upgrade.display_name


func _card(upgrade: UpgradeDef, base: UnitDef, owned: Array[UpgradeDef], icons: UiIcons) -> Button:
	var card := Button.new()
	card.name = "Upgrade_%s" % upgrade.id
	card.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	card.pressed.connect(_on_card_pressed.bind(upgrade))
	card.set_meta(ButtonFx.OWN_MOTION, true)
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 20
	row.offset_right = -20
	row.offset_top = 16
	row.offset_bottom = -16
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = card_icon(upgrade, base, icons)
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	_icons[upgrade.id] = icon
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 4)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(_line(upgrade.display_name, 30, Color(1.0, 0.86, 0.5)))
	var tag: Label = _line(_tag(upgrade, base, owned), 20, Color(0.66, 0.62, 0.80))
	text.add_child(tag)
	text.add_child(_line(upgrade.description, 22, Color(0.93, 0.90, 1.0)))
	var numbers: PackedStringArray = UpgradePreview.lines(base, owned, upgrade)
	if not numbers.is_empty():
		text.add_child(_line("\n".join(numbers), 22, NUMBERS_COLOR))
	return card


## The card's icon: its own, else the icon of the spell it changes. Passives may have none.
static func card_icon(upgrade: UpgradeDef, base: UnitDef, icons: UiIcons) -> Texture2D:
	if upgrade.icon != null:
		return upgrade.icon
	for ability: AbilityDef in base.abilities:
		if upgrade.attaches_to == ability.id or ability.tags.has(upgrade.attaches_to_tag):
			return ability.icon
	for change: StatChange in upgrade.changes:
		for ability: AbilityDef in base.abilities:
			if change.ability_id == ability.id:
				return ability.icon
	return icons.passive if icons != null else null


## "Fireball · Pyromancer build (you have 1)", or "Passive".
static func _tag(upgrade: UpgradeDef, base: UnitDef, owned: Array[UpgradeDef]) -> String:
	var parts: PackedStringArray = []
	for ability: AbilityDef in base.abilities:
		if ability.id == upgrade.attaches_to:
			parts.append(ability.display_name)
	if upgrade.attaches_to_tag != &"":
		parts.append("every %s spell" % upgrade.attaches_to_tag)
	if parts.is_empty():
		parts.append("Passive")
	if upgrade.build != &"":
		var have: int = owned.filter(func(o: UpgradeDef) -> bool: return o.build == upgrade.build).size()
		var build_text: String = "%s build" % String(upgrade.build).capitalize()
		parts.append(build_text + (" (you have %d)" % have if have > 0 else ""))
	return "  ·  ".join(parts)


static func _line(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
