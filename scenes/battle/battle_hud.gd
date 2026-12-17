class_name BattleHud
extends Control
## The battle screen's controls: the top bar (fight and round with the speed button, then the
## turn order, then the hint), the action bar (AP pips, spells, Cancel / Undo, End turn) and the
## overlays (upgrade pick, Guild notice, run summary). It only shows what Battle tells it to and
## reports presses as signals; it never reads or changes the battle itself.
##
## Portrait: top bar across the top, action bar across the bottom. Landscape (desktop): the
## action bar becomes a column on the right edge, so the board gets the full height.

signal ability_pressed(ability_id: StringName)
## A long press on a spell button: show its tooltip.
signal ability_held(ability_id: StringName)
## A tap on a spell that cannot be cast now (too little AP, cooling down).
signal ability_refused(ability_id: StringName)
signal cancel_pressed
signal end_turn_pressed
signal speed_pressed
signal upgrade_chosen(upgrade: UpgradeDef)
signal copy_log_pressed
signal notice_closed
## The layout changed (rotation, resize): the board's camera should reframe.
signal layout_changed

## What the HUD shows, filled in by Battle on every update.
class Model:
	extends RefCounted
	var header: String = ""
	var hint: String = ""
	## Whose turn the screen shows (during hero playback, behind the state's).
	var acting: int = -1
	var ap_current: int = 0
	var ap_maximum: int = 0
	var ap_per_turn: int = 0
	var free_steps: int = 0
	var preview_cost: int = 0
	var speed: float = 1.0
	var cancel_text: String = "Cancel"
	var cancel_enabled: bool = false
	var end_text: String = "End turn"
	var end_enabled: bool = false
	## The spell being aimed (gold rim), or empty.
	var armed: StringName = &""
	## No spell can be pressed (animations playing, fight over).
	var locked: bool = false
	## Spell id -> turns left on its cooldown.
	var cooldowns: Dictionary = {}

## Hold a spell button this long for its tooltip instead of arming it.
const LONG_PRESS_SECONDS: float = 0.5
## Wider than this (width / height) is landscape.
const LANDSCAPE_ASPECT: float = 1.1
## Canvas units at the top kept clear of the board: the header row, the turn strip and a
## two-line hint.
const TOP_RESERVE: float = 300.0
## Portrait: the board's band sits this much higher than the HUD bars alone would put it, for
## air between the board and the AP pips. With a two-line hint the far wall's top tucks under it.
const BOARD_LIFT: float = 24.0
## The speed button looks this much shorter than it is, above and below: its row stays slim,
## and its tap area reaches up into the top margin and down into the gap under the row.
const SPEED_REACH_UP: float = 24.0
const SPEED_REACH_DOWN: float = 10.0
## And its box draws this much inside its slot, top and bottom: shorter to look at, same to tap.
const SPEED_INSET: float = 5.0
## Landscape: width of the right-hand action column, in canvas units.
const SIDE_WIDTH: float = 460.0

## The "Your turn" / "Heroes' turn" strip over the board.
var banner: TurnBanner
## Who said what: last words, the Archmage's remarks.
var subtitle: Subtitle

var _icons: UiIcons
var _abilities: Array[AbilityDef] = []
var _ability_buttons: Dictionary[StringName, Button] = {}
var _held: StringName = &""
var _hold_token: int = 0
var _swallow_press: bool = false
## The last refresh said nothing can be pressed (playback, fight over).
var _locked: bool = false
## The Resolve counter, beside the fight and round in the header row.
var _resolve: Label
var _landscape: bool = false
var _summary: RunSummary
var _pick: UpgradePick
var _notice: GuildNotice

@onready var _top: MarginContainer = %TopMargin
@onready var _status: Label = %StatusLabel
@onready var _header: Label = %HeaderLabel
@onready var _ap_pips: ApPips = %ApPips
@onready var _steps_label: Label = %StepsLabel
@onready var _turn_strip: TurnStrip = %TurnStrip
@onready var _speed_button: Button = %SpeedButton
@onready var _action_bar: MarginContainer = %ActionBar
@onready var _ability_grid: GridContainer = %AbilityRow
@onready var _cancel_button: Button = %CancelButton
@onready var _end_turn_button: Button = %EndTurnButton


func _ready() -> void:
	_speed_button.pressed.connect(func() -> void: speed_pressed.emit())
	_resolve = TurnStrip.resolve_badge()
	_header.add_sibling(_resolve)
	_cancel_button.pressed.connect(func() -> void: cancel_pressed.emit())
	_end_turn_button.pressed.connect(func() -> void: end_turn_pressed.emit())
	banner = TurnBanner.new()
	add_child(banner)
	subtitle = Subtitle.new()
	add_child(subtitle)
	_summary = RunSummary.new()
	_summary.copy_pressed.connect(func() -> void: copy_log_pressed.emit())
	add_child(_summary)
	_pick = UpgradePick.new()
	_pick.chosen.connect(_on_upgrade_taken)
	add_child(_pick)
	_notice = GuildNotice.new()
	_notice.closed.connect(func() -> void: notice_closed.emit())
	add_child(_notice)
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()


## Builds the spell buttons and puts the icons on. Call once, before the first refresh.
func setup(abilities: Array[AbilityDef], icons: UiIcons) -> void:
	_icons = icons if icons != null else UiIcons.new()
	_abilities = abilities
	ButtonFx.dress(_end_turn_button, _icons.end_turn, 40, true)
	ButtonFx.dress(_cancel_button, _icons.cancel, 36, true)
	ButtonFx.dress(_speed_button, _icons.speed, 32, true)
	_reach_beyond_its_look(_speed_button, SPEED_REACH_UP, SPEED_REACH_DOWN, SPEED_INSET)
	for ability: AbilityDef in abilities:
		var button := Button.new()
		button.name = "Ability_%s" % ability.id
		button.custom_minimum_size = Vector2(0, 132)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 18)
		ButtonFx.dress(button, ability.icon, 60)
		button.pressed.connect(_on_ability_pressed.bind(ability.id))
		button.gui_input.connect(_on_ability_gui_input.bind(ability.id))
		_ability_grid.add_child(button)
		_ability_buttons[ability.id] = button
	_apply_layout()  # the action bar is as tall as its rows, spell buttons included


func refresh(state: BattleState, boss_id: int, model: Model) -> void:
	_header.text = model.header
	_ap_pips.set_ap(model.ap_current, model.ap_maximum, model.ap_per_turn, model.preview_cost)
	# One piece (no-break spaces), so it never splits.
	_steps_label.text = "%d/%d\u00a0AP" % [model.ap_current, model.ap_maximum]
	if model.free_steps > 0:
		_steps_label.text += "  +%d\u00a0free\u00a0step%s" % [model.free_steps, "" if model.free_steps == 1 else "s"]
	_status.text = model.hint
	_turn_strip.show_order(state, boss_id, model.acting if model.acting >= 0 else state.active().id)
	_resolve.text = TurnStrip.resolve_text(state)
	_resolve.visible = _resolve.text != ""
	_speed_button.text = "%dx" % roundi(model.speed)
	ButtonFx.centre_beside(_speed_button)
	_cancel_button.text = model.cancel_text
	_cancel_button.disabled = not model.cancel_enabled
	_end_turn_button.text = model.end_text
	ButtonFx.centre_beside(_cancel_button)
	ButtonFx.centre_beside(_end_turn_button)
	_end_turn_button.disabled = not model.end_enabled
	_locked = model.locked
	for ability: AbilityDef in _abilities:
		var button: Button = _ability_buttons[ability.id]
		var cooldown: int = model.cooldowns.get(ability.id, 0)
		var cost_text: String = "CD %d" % cooldown if cooldown > 0 else "%d AP" % ability.ap_cost
		button.text = "%s\n%s" % [ability.display_name, cost_text]
		button.disabled = model.locked or cooldown > 0 or ability.ap_cost > model.ap_current
		button.theme_type_variation = &"ArmedButton" if ability.id == model.armed else &""


## Spell data changes between fights (upgrades): the buttons show the new costs.
func set_abilities(abilities: Array[AbilityDef]) -> void:
	_abilities = abilities


## Everything the top of the screen says, for traces.
func text() -> String:
	var resolve: String = "   " + _resolve.text if _resolve.visible else ""
	return "%s%s   %s\n%s" % [_header.text, resolve, _steps_label.text, _status.text]


func show_summary(text_shown: String) -> void:
	_summary.show_run(text_shown)


func hide_summary() -> void:
	_summary.visible = false


func summary_text() -> String:
	return _summary.text() if _summary.visible else ""


func show_pick(offer: Array[UpgradeDef], base: UnitDef, owned: Array[UpgradeDef], heading: String) -> void:
	_pick.show_offer(offer, base, owned, heading, _icons)
	_action_bar.visible = false
	subtitle.hide_now()  # the quip is on the heading; a line left under the dim is just noise


func hide_pick() -> void:
	_pick.close()
	_action_bar.visible = true


func picking() -> bool:
	return _pick.visible


## The selected card while picking (first tap), or empty.
func selected_upgrade() -> StringName:
	return _pick.selected()


func show_notice(title: String, body: String) -> void:
	_notice.open(title, body)


func hide_notice() -> void:
	_notice.visible = false


func notice_text() -> String:
	return _notice.text()


func notice_showing() -> bool:
	return _notice.visible


## True when the board takes the full height and the controls sit in a right-hand column.
func landscape() -> bool:
	return _landscape


## The fractions of the screen the HUD covers, for the camera: [top, bottom, right].
func insets() -> Array[float]:
	var visible_size: Vector2 = get_viewport().get_visible_rect().size
	var height: float = maxf(visible_size.y, 1.0)
	if _landscape:
		return [TOP_RESERVE / height, 0.0, SIDE_WIDTH / maxf(visible_size.x, 1.0)]
	return [(TOP_RESERVE - BOARD_LIFT) / height, (-_action_bar.offset_top + BOARD_LIFT) / height, 0.0]


## The turn-order strip: Battle marks the selected hero on it and hears its taps.
func turn_strip() -> TurnStrip:
	return _turn_strip


## Every visible button's name -> size, centre (window pixels), disabled and text.
func debug_buttons() -> Dictionary:
	var visible_size: Vector2 = get_viewport().get_visible_rect().size
	var scale: Vector2 = Vector2(get_window().size) / visible_size
	var found: Dictionary = {}
	for node: Node in find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree():
			continue
		var rect: Rect2 = button.get_global_rect()
		var centre: Vector2 = (rect.position + rect.size * 0.5) * scale
		found[String(button.name)] = {
			"size": [rect.size.x * scale.x, rect.size.y * scale.y],
			"center": [centre.x, centre.y],
			"disabled": button.disabled,
			"text": button.text,
		}
	return found


## A spell's button, to animate (a refused press, a fresh upgrade).
func ability_button(ability_id: StringName) -> Button:
	return _ability_buttons.get(ability_id)


func _apply_layout() -> void:
	var visible_size: Vector2 = get_viewport().get_visible_rect().size
	_landscape = visible_size.x / maxf(visible_size.y, 1.0) > LANDSCAPE_ASPECT
	if _landscape:
		# A column down the right edge: spells two by two, then Cancel and End turn.
		_action_bar.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		_action_bar.offset_left = -SIDE_WIDTH
		_action_bar.offset_top = 0.0
		_action_bar.offset_right = 0.0
		_action_bar.offset_bottom = 0.0
		_action_bar.add_theme_constant_override("margin_top", 40)
		_ability_grid.columns = 2
		_top.offset_right = -SIDE_WIDTH
		# The summary card stays over the board, clear of the column's New run button.
		_summary.anchor_right = 1.0 - (SIDE_WIDTH + 40.0) / maxf(visible_size.x, 1.0)
		banner.anchor_right = 1.0 - SIDE_WIDTH / maxf(visible_size.x, 1.0)
		subtitle.place(1.0 - SIDE_WIDTH / maxf(visible_size.x, 1.0), 60.0, SIDE_WIDTH - 90.0)
	else:
		_action_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_action_bar.offset_left = 0.0
		_action_bar.offset_right = 0.0
		_action_bar.offset_bottom = 0.0
		_action_bar.add_theme_constant_override("margin_top", 0)
		_ability_grid.columns = maxi(_ability_grid.get_child_count(), 5)
		_action_bar.offset_top = -_action_bar.get_combined_minimum_size().y
		_top.offset_right = 0.0
		_summary.anchor_right = RunSummary.ANCHOR_RIGHT
		banner.anchor_right = 1.0
		subtitle.place(0.0, -_action_bar.offset_top + 8.0, 600.0)
	layout_changed.emit()


## Makes `button`'s tap area reach `up` and `down` canvas units past its slot: the rect grows,
## its look (every state's box, and the content inside it) stays in the slot, drawn `inset`
## units in from the slot's top and bottom.
func _reach_beyond_its_look(button: Button, up: float, down: float, inset: float = 0.0) -> void:
	button.offset_top = -up
	button.offset_bottom = down
	for state: StringName in ButtonFx.BUTTON_STATES:
		var style: StyleBox = button.get_theme_stylebox(state).duplicate() as StyleBox
		# The content stays centred in the slot: an even inset needs no extra padding.
		style.content_margin_top = maxf(style.content_margin_top, 0.0) + up
		style.content_margin_bottom = maxf(style.content_margin_bottom, 0.0) + down
		if style is StyleBoxFlat:
			(style as StyleBoxFlat).expand_margin_top = -up - inset
			(style as StyleBoxFlat).expand_margin_bottom = -down - inset
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())  # a focus ring would show the full rect


## A card is taken: the battle moves on at once, and the card's picture flies to the spell it
## changes.
func _on_upgrade_taken(upgrade: UpgradeDef) -> void:
	var picture: Dictionary = _pick.card_icon_at(upgrade.id)
	upgrade_chosen.emit(upgrade)
	var target: Button = _ability_buttons.get(upgrade.attaches_to)
	if target == null:
		for ability: AbilityDef in _abilities:
			if upgrade.attaches_to_tag != &"" and ability.tags.has(upgrade.attaches_to_tag):
				target = _ability_buttons[ability.id]
				break
	if picture.is_empty() or target == null or not target.is_visible_in_tree():
		return
	var rect: Rect2 = picture["rect"]
	var ghost := TextureRect.new()
	ghost.texture = picture["texture"]
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.size = rect.size
	ghost.pivot_offset = rect.size * 0.5
	ghost.global_position = rect.position
	add_child(ghost)
	var landing: Vector2 = target.get_global_rect().get_center() - rect.size * 0.5
	var flight: Tween = ghost.create_tween().set_parallel()
	flight.tween_property(ghost, "global_position", landing, 0.5).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	flight.tween_property(ghost, "scale", Vector2.ONE * 0.45, 0.5).set_ease(Tween.EASE_IN)
	flight.tween_property(ghost, "modulate:a", 0.0, 0.15).set_delay(0.42)
	flight.chain().tween_callback(ghost.queue_free)


func _on_ability_pressed(ability_id: StringName) -> void:
	if _swallow_press:
		return
	ability_pressed.emit(ability_id)


## Long-press: holding a button shows its tooltip, and the release that follows does not arm it.
func _on_ability_gui_input(event: InputEvent, ability_id: StringName) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_held = ability_id
		_hold_token += 1
		get_tree().create_timer(LONG_PRESS_SECONDS).timeout.connect(_on_hold_elapsed.bind(_hold_token))
		return
	_held = &""
	if _swallow_press:
		_end_swallow.call_deferred()
		return
	var button: Button = _ability_buttons[ability_id]
	if button.disabled and not _locked and button.get_global_rect().has_point(click.global_position):
		ability_refused.emit(ability_id)


func _on_hold_elapsed(token: int) -> void:
	if token != _hold_token or _held == &"":
		return
	_swallow_press = true
	ability_held.emit(_held)


func _end_swallow() -> void:
	_swallow_press = false
