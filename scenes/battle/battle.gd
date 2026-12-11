class_name Battle
extends Node3D
## Battle scene root. Owns the BattleState, turns taps and buttons into commands for the rules
## in scripts/core, and hands the resulting events to the presenter to animate. It holds no
## rules itself: what is reachable, what a spell can target and what a command does all come
## from Rules and Targeting.
##
## Input, always "preview, then tap again to commit":
##   move:  tap a violet tile to see the walk and its AP cost, tap it again to go.
##   spell: press its button, tap a lit target to see the area and who it would hit, tap it
##          again to cast. Self spells preview at once; press the button again to cast.
## Tapping anywhere that is not a target, or pressing Cancel, backs out.

enum InputState { IDLE, MOVE_PREVIEW, TARGETING, CAST_PREVIEW, LOCKED }

const LAYER_REACH: StringName = &"reach"
const LAYER_PATH: StringName = &"path"
const LAYER_TARGETS: StringName = &"targets"
const LAYER_AREA: StringName = &"area"
## Tiles a hero has marked for a declared wind-up. Never cleared by previews.
const LAYER_WINDUP: StringName = &"windup"
const LAYER_GROUND: StringName = &"ground"
## Where a tapped hero could hit next turn.
const LAYER_THREAT: StringName = &"threat"
const THREAT_COLOR: Color = Color(1.0, 0.75, 0.10, 0.45)
## Hold an ability button this long for its tooltip instead of arming it.
const LONG_PRESS_SECONDS: float = 0.5
## End turn asks first when more AP than this would be lost.
## TODO(review): asks every turn it applies, not once per run; see DECISIONS_TO_REVIEW.md.
const WASTE_WARNING: int = 2
const REACH_COLOR: Color = Color(0.60, 0.30, 1.0, 0.28)
const PATH_COLOR: Color = Color(0.80, 0.92, 1.0, 0.75)
const TARGET_COLOR: Color = Color(0.75, 0.92, 1.0, 0.45)
const AREA_COLOR: Color = Color(1.0, 0.45, 0.20, 0.65)
const WINDUP_COLOR: Color = Color(0.90, 0.12, 0.10, 0.55)
const GROUND_COLOR: Color = Color(1.0, 0.30, 0.0, 0.75)
## Canvas units at the top kept clear of the board for the turn strip and three status lines.
const HUD_TOP_RESERVE: float = 300.0
## The boss is always unit 0 (see BattleSetup).
const BOSS_ID: int = 0

@export var board: BoardDef
@export var boss_def: UnitDef
## The encounters of a run, in order. Its seed draws which party appears in each slot.
@export var run_def: RunDef
## Seeds the tie-breaks in turn order; all battle randomness comes from this.
@export var rng_seed: int = 1
## Where the once-only hints remember what they have shown.
@export var hints_path: String = "user://settings.json"
## Save the run after each encounter and pick. Off by default so scenarios that load this scene
## directly never touch a player's save; the main scene turns it on.
@export var autosave: bool = false
@export var save_path: String = "user://run.json"
## The HUD's button icons. Empty slots fall back to text (see art/icons/README.md).
@export var ui_icons: UiIcons

## Set by the main scene before this enters the tree, to continue a saved run.
var resume_run: Run
var resume_log: RunLog
var resume_offer: bool = false

var _state: BattleState
var _input_state: InputState = InputState.IDLE
## The tile a previewed move would end on, when in MOVE_PREVIEW.
var _preview_target: Vector2i = Vector2i.ZERO
var _preview_path: Array[Vector2i] = []
## The spell being aimed, and the tile it is aimed at once CAST_PREVIEW.
var _ability: AbilityDef
var _cast_target: Vector2i = Vector2i.ZERO
var _presenter: EventPresenter
## AI noise for the current encounter: the run's "ai" stream.
var _ai_rng := RandomNumberGenerator.new()
## Heroes play their own turns with HeroAI. Scenarios that stage positions can switch it off.
var _hero_ai: bool = true
var _run: Run
## True once the encounter has a result: the End turn button then moves the run on.
var _over: bool = false
var _outcome: Run.Outcome = Run.Outcome.CONTINUE
var _encounter_number: int = 1
## The upgrades on offer after a win, until one is picked.
var _offer: Array[UpgradeDef] = []
## The hero whose info card and threat range are showing, or -1.
var _inspected: int = -1
var _hints: HintBook
## A once-only hint, shown under the regular one until the boss next acts.
var _once_hint: String = ""
## End turn was pressed once with AP to lose; the next press ends the turn.
var _confirm_end: bool = false
## Long-press tracking for the ability buttons.
var _held: StringName = &""
var _hold_token: int = 0
var _tooltip: String = ""
var _swallow_press: bool = false
var _log: RunLog
## The run as it stood when this fight began: the setup half of its BattleRecord.
var _setup: Dictionary = {}
## True while the events being played include the heroes' turns (after End turn).
var _hero_turns_playing: bool = false
var _summary: RunSummary
var _offer_buttons: Dictionary[StringName, Button] = {}
var _last_taken: UpgradeDef
var _ability_buttons: Dictionary[StringName, Button] = {}

@onready var _board_view: BoardView = %BoardView
@onready var _camera: BoardCamera = %Camera
@onready var _status: Label = %StatusLabel
@onready var _header: Label = %HeaderLabel
@onready var _ap_pips: ApPips = %ApPips
@onready var _steps_label: Label = %StepsLabel
@onready var _turn_strip: TurnStrip = %TurnStrip
@onready var _speed_button: Button = %SpeedButton
@onready var _ability_row: HBoxContainer = %AbilityRow
@onready var _cancel_button: Button = %CancelButton
@onready var _end_turn_button: Button = %EndTurnButton


func _ready() -> void:
	if ui_icons == null:
		ui_icons = UiIcons.new()
	_dress_button(_end_turn_button, ui_icons.end_turn)
	_dress_button(_cancel_button, ui_icons.cancel)
	_dress_button(_speed_button, ui_icons.speed, 40)
	if board == null:
		push_error("Battle has no BoardDef assigned")
		board = BoardDef.new()
	if boss_def == null:
		push_error("Battle has no boss UnitDef assigned")
		boss_def = UnitDef.new()
	_board_view.show_board(board)
	get_viewport().size_changed.connect(_frame_camera)
	_frame_camera()

	_presenter = EventPresenter.new()
	_presenter.setup(_board_view)
	_presenter.finished.connect(_on_presenter_finished)
	add_child(_presenter)

	if run_def == null:
		push_error("Battle has no RunDef assigned")
		run_def = RunDef.new()
	_run = resume_run if resume_run != null else Run.new(run_def, boss_def, rng_seed)
	_log = resume_log if resume_log != null else RunLog.new(BuildInfo.version(), _run.run_seed)
	_hints = HintBook.new(hints_path)
	(%VersionLabel as Label).text = "build %s" % BuildInfo.version()
	_presenter.speed = clampf(float(_hints.setting("hero_speed", 1.0)), 1.0, 3.0)
	_speed_button.pressed.connect(_on_speed_pressed)
	_summary = RunSummary.new()
	_summary.copy_pressed.connect(_on_copy_log)
	%UiRoot.add_child(_summary)
	_build_ability_buttons()
	_cancel_button.pressed.connect(_cancel_preview)
	_end_turn_button.pressed.connect(_on_end_turn_pressed)
	_begin_encounter()
	if resume_offer:
		# Reloaded while choosing an upgrade: choose it before this fight starts.
		_show_offer(_run.offer())
		_input_state = InputState.LOCKED
		_clear_highlights()
		_save(true)
		_update_status()


## Starts the run's current encounter (or `party_override`, for staging): fresh views, a fresh
## battle with the boss at its carried-over health, and the heroes' opening turns.
func _begin_encounter(party_override: Array[UnitDef] = []) -> void:
	_presenter.clear()
	_over = false
	_ability = null
	_preview_path = []
	_encounter_number = _run.index + 1
	_setup = _run.to_dict()
	_state = _run.new_battle(board, boss_def, party_override)
	_ai_rng = _run.stream("ai")
	var opening: Array[BattleEvent] = Rules.begin(_state)
	_log.begin_encounter(_encounter_number, _state)
	_pass_hero_turns(opening)
	_log.observe(_state, opening)
	_save(false)
	for unit: UnitState in _state.units:
		_spawn_view(unit)
		_presenter.set_hp(unit.id, unit.hp)
	_input_state = InputState.IDLE
	_show_reach()


## What scenario traces and the dev bridge record at each step.
func debug_state() -> Dictionary:
	var pillars: Array = []
	for y: int in board.height:
		for x: int in board.width:
			if board.tile_at(Vector2i(x, y)) == BoardDef.Tile.PILLAR:
				pillars.append([x, y])
	var doors: Array = []
	for door: Vector2i in board.doors:
		doors.append([door.x, door.y])
	var units: Array = []
	for unit: UnitState in _state.units:
		units.append({
			"id": unit.id,
			"name": unit.def.display_name,
			"team": unit.team,
			"cell": [unit.pos.x, unit.pos.y],
			"hp": unit.hp,
			"statuses": unit.statuses.duplicate(),
			"shield": unit.shield,
			"trait": unit.def.trait_name,
			"label": _presenter.label_of(unit.id),
		})
	var boss: UnitState = _state.unit(BOSS_ID)
	var preview: Array = []
	for step: Vector2i in _preview_path:
		preview.append([step.x, step.y])
	return {
		"board": {
			"width": board.width,
			"height": board.height,
			"throne": [board.throne.x, board.throne.y],
			"doors": doors,
			"pillars": pillars,
		},
		"turn_owner": "boss" if _state.active().team == Team.BOSS else "hero",
		"round": _state.round_number,
		"turn_order": _state.turn_order.duplicate(),
		"boss_ap": boss.ap.current,
		"ap": {
			"current": boss.ap.current,
			"maximum": boss.ap.maximum,
			"banked": boss.ap.banked,
			"move_pool": boss.ap.move_pool,
		},
		"cooldowns": boss.cooldowns.duplicate(),
		"units": units,
		"confirm_end": _confirm_end,
		"inspected": _inspected,
		"threat": _board_view.layer_cells(LAYER_THREAT).size(),
		"turn_strip": _turn_strip.get_children().filter(
			func(chip: Node) -> bool: return not chip.is_queued_for_deletion()).map(
			func(chip: Node) -> String: return (chip.get_child(0) as Label).text),
		"ground": _state.ground.keys().map(func(t: Vector2i) -> Array: return [t.x, t.y]),
		"input_state": InputState.keys()[_input_state],
		"preview": preview,
		"selected_ability": String(_ability.id) if _ability != null else "",
		"cast_target": [_cast_target.x, _cast_target.y] if _input_state == InputState.CAST_PREVIEW else [],
		"winner": _winner_name(),
		"hint": "%s   %s\n%s" % [_header.text, _steps_label.text, _status.text],
		"encounter": _encounter_number,
		"encounters": _run.encounter_count(),
		"boss_carry": _run.boss_hp,
		"over": _over,
		"summary": _summary.text() if _summary.visible else "",
		"log": _log.to_dict(),
		"windups": _windups(),
		"offer": _offer.map(func(u: UpgradeDef) -> String: return String(u.id)),
		"upgrades": _run.upgrades.map(func(u: UpgradeDef) -> String: return String(u.id)),
		"run_outcome": Run.Outcome.keys()[_outcome] if _over else "",
		"animating": _presenter.playing,
		"speed": _presenter.speed,
	}


func _windups() -> Array:
	var found: Array = []
	for unit: UnitState in _state.units:
		if unit.is_alive() and unit.has_windup():
			var tiles: Array = []
			for tile: Vector2i in unit.windup_tiles:
				tiles.append([tile.x, tile.y])
			found.append({"unit": unit.id, "ability": String(unit.windup_ability), "tiles": tiles})
	return found


## Window-pixel size and centre of each action button, so scenarios can tap them and check
## they are big enough for a finger. Spell buttons are keyed "Ability_<id>".
func debug_buttons() -> Dictionary:
	var visible: Vector2 = get_viewport().get_visible_rect().size
	var scale: Vector2 = Vector2(get_window().size) / visible
	var found: Dictionary = {}
	var all: Array[Button] = [_cancel_button, _end_turn_button, _speed_button]
	all.append_array(_ability_buttons.values())
	all.append_array(_offer_buttons.values())
	for node: Node in _summary.find_children("*", "Button", true, false):
		all.append(node as Button)
	for button: Button in all:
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


## A cell's centre in viewport coordinates (the stretched canvas, not the window), so
## scenarios and the bridge never hard-code positions. Use debug_cell_to_window to tap it.
func debug_cell_to_screen(x: int, y: int) -> Vector2:
	return _camera.unproject_position(_board_view.cell_to_world(Vector2i(x, y)))


## The same point in window pixels: what DevInput.tap expects and what screenshots use.
func debug_cell_to_window(x: int, y: int) -> Vector2:
	var visible: Vector2 = get_viewport().get_visible_rect().size
	var scale: Vector2 = Vector2(get_window().size) / visible
	return debug_cell_to_screen(x, y) * scale


## Test hook: restart the current encounter against these hero ids ("knight", "ranger", "cleric"),
## so a scenario does not depend on which party the seed drew.
func debug_start_party(hero_ids: Array) -> void:
	var party: Array[UnitDef] = []
	for hero_id: String in hero_ids:
		party.append(load("res://data/units/%s.tres" % hero_id))
	_begin_encounter(party)


## Test hook: jump the run to encounter `encounter_index` (0-based) with these upgrade ids
## taken, and start it, so a scenario can stage the finale or a late build.
func debug_jump(encounter_index: int, upgrade_ids: Array) -> void:
	_run.index = encounter_index
	for upgrade_id: String in upgrade_ids:
		_run.take(load("res://data/upgrades/%s.tres" % upgrade_id))
	_begin_encounter()


## Test hook: jump the battle's round counter (Resolve and its counter read it).
func debug_set_round(round_number: int) -> void:
	_state.round_number = round_number
	_update_status()


## Test hook: forget every once-only hint, so a scenario sees them fresh.
func debug_reset_hints() -> void:
	_hints.reset()
	_once_hint = ""


## Test hook: with the AI off, heroes pass their turns, so a staged position stays put.
func debug_set_hero_ai(enabled: bool) -> void:
	_hero_ai = enabled


## Test hook: put a unit on a tile and (optionally) set its health, bypassing the rules, so a
## scenario can stage a position. Never used by the game.
func debug_place_unit(unit_id: int, x: int, y: int, hp: int = -1) -> void:
	var unit: UnitState = _state.unit(unit_id)
	unit.pos = Vector2i(x, y)
	if hp >= 0:
		unit.hp = hp
	_presenter.teleport(unit_id, _board_view.cell_to_world(unit.pos))
	_presenter.set_hp(unit_id, unit.hp)
	_cancel_preview()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or button.pressed:
		return
	if button.is_canceled():
		return  # Safari took the touch for a gesture: not a tap
	if _presenter.playing:
		_presenter.skip()  # a tap while turns play out skips to the end
		return
	var cell: Variant = _cell_at_screen(button.position)
	if cell != null:
		_on_cell_tapped(cell as Vector2i)


func _on_cell_tapped(cell: Vector2i) -> void:
	if _input_state == InputState.LOCKED:
		return
	_dismiss_info()
	match _input_state:
		InputState.TARGETING, InputState.CAST_PREVIEW:
			_on_target_tapped(cell)
		_:
			var occupant: UnitState = _state.unit_at(cell)
			if occupant != null and occupant.team == Team.HERO and occupant.is_alive():
				_inspect(occupant)
			else:
				_on_move_tapped(cell)


## Info card and threat range for a tapped hero.
func _inspect(hero: UnitState) -> void:
	_cancel_preview()
	_inspected = hero.id
	_board_view.clear_tiles(LAYER_REACH)
	_board_view.show_tiles(LAYER_THREAT, Threat.tiles(_state, hero.id), THREAT_COLOR)
	_update_status()


## Clears the info card, the tooltip and a pending End turn confirmation.
func _dismiss_info() -> void:
	_inspected = -1
	_tooltip = ""
	_confirm_end = false
	_board_view.clear_tiles(LAYER_THREAT)


func _on_move_tapped(cell: Vector2i) -> void:
	if not Rules.reachable_tiles(_state, BOSS_ID).has(cell):
		_cancel_preview()
		return
	if _input_state == InputState.MOVE_PREVIEW and cell == _preview_target:
		_confirm_move()
		return
	_preview_target = cell
	_preview_path = Rules.path_for(_state, BOSS_ID, cell)
	_input_state = InputState.MOVE_PREVIEW
	_board_view.show_tiles(LAYER_PATH, _preview_path, PATH_COLOR)
	_update_status()


func _on_target_tapped(cell: Vector2i) -> void:
	var boss: UnitState = _state.unit(BOSS_ID)
	if not Targeting.is_valid(_state, boss, _ability, cell):
		_cancel_preview()
		return
	if _input_state == InputState.CAST_PREVIEW and cell == _cast_target:
		_confirm_cast()
		return
	_preview_cast(cell)


func _on_ability_pressed(ability_id: StringName) -> void:
	if _input_state == InputState.LOCKED or _swallow_press:
		return
	_dismiss_info()
	var ability: AbilityDef = _state.unit(BOSS_ID).ability(ability_id)
	if ability == _ability and _input_state == InputState.CAST_PREVIEW:
		_confirm_cast()
		return
	_ability = ability
	_preview_path = []
	_input_state = InputState.TARGETING
	_clear_highlights()
	var boss: UnitState = _state.unit(BOSS_ID)
	if ability.shape == AbilityDef.Shape.SELF:
		_preview_cast(boss.pos)
		return
	_board_view.show_tiles(LAYER_TARGETS, Targeting.valid_targets(_state, boss, ability), TARGET_COLOR)
	_update_status()


func _preview_cast(target: Vector2i) -> void:
	_cast_target = target
	_input_state = InputState.CAST_PREVIEW
	var boss: UnitState = _state.unit(BOSS_ID)
	_board_view.show_tiles(LAYER_AREA, Targeting.area(_state, boss, _ability, target), AREA_COLOR)
	_update_status()


func _confirm_move() -> void:
	_once_hint = ""
	var events: Array[BattleEvent] = Rules.apply(_state, MoveCommand.create(BOSS_ID, _preview_path))
	_lock_and_play(events)


func _confirm_cast() -> void:
	_once_hint = ""
	var command := CastCommand.create(BOSS_ID, _ability.id, _cast_target)
	var events: Array[BattleEvent] = Rules.apply(_state, command)
	_lock_and_play(events)


func _on_end_turn_pressed() -> void:
	if _over:
		_advance_run()
		return
	if _input_state == InputState.LOCKED:
		return
	var boss: UnitState = _state.unit(BOSS_ID)
	if boss.ap.wasted_if_ended() > WASTE_WARNING and not _confirm_end:
		_dismiss_info()
		_cancel_preview()
		_confirm_end = true
		_update_status()
		return
	_dismiss_info()
	_once_hint = ""
	if boss.ap.current > 0:
		_note_hint(&"ap_left")
	_log.note_end_turn(boss.ap.current)
	var events: Array[BattleEvent] = Rules.apply(_state, EndTurnCommand.create(BOSS_ID))
	_pass_hero_turns(events)
	_hero_turns_playing = true
	_lock_and_play(events)


## Swaps the spell buttons for the upgrade choices (nothing happens if there are none to offer).
func _show_offer(offer: Array[UpgradeDef]) -> void:
	_offer = offer
	if not offer.is_empty():
		_note_hint(&"offer")
	for upgrade: UpgradeDef in offer:
		var button := Button.new()
		button.name = "Upgrade_%s" % upgrade.id
		button.custom_minimum_size = Vector2(0, 150)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 18)
		_dress_button(button, _upgrade_icon(upgrade), 56)
		button.text = "%s\n%s" % [upgrade.display_name, upgrade.description]
		button.pressed.connect(_on_upgrade_pressed.bind(upgrade))
		_ability_row.add_child(button)
		_offer_buttons[upgrade.id] = button
	for button: Button in _ability_buttons.values():
		button.visible = offer.is_empty()


## The card's icon: its own, else the icon of the spell it changes. Passives may have none.
func _upgrade_icon(upgrade: UpgradeDef) -> Texture2D:
	if upgrade.icon != null:
		return upgrade.icon
	for ability: AbilityDef in boss_def.abilities:
		if upgrade.attaches_to == ability.id or ability.tags.has(upgrade.attaches_to_tag):
			return ability.icon
	for change: StatChange in upgrade.changes:
		for ability: AbilityDef in boss_def.abilities:
			if change.ability_id == ability.id:
				return ability.icon
	return null


func _on_upgrade_pressed(upgrade: UpgradeDef) -> void:
	_log.note_offer(_offer, upgrade)
	_run.take(upgrade)
	_last_taken = upgrade
	_clear_offer()
	_save(false)
	if not _over:
		# A resumed pick: build the fight it was waiting on again so the upgrade is in it. The
		# seed's streams make it the same party and the same opening.
		_begin_encounter()
	_update_status()


func _clear_offer() -> void:
	for button: Button in _offer_buttons.values():
		button.queue_free()
	_offer_buttons.clear()
	_offer = []
	for button: Button in _ability_buttons.values():
		button.visible = true


## After a result: on to the next encounter, or a brand new run if this one is finished.
func _advance_run() -> void:
	_clear_offer()
	_summary.visible = false
	if _outcome != Run.Outcome.CONTINUE:
		_run = Run.new(run_def, boss_def, _run.run_seed + 1)
		_log = RunLog.new(BuildInfo.version(), _run.run_seed)
	_begin_encounter()


## Cycles the playback speed 1x, 2x, 3x and remembers it.
func _on_speed_pressed() -> void:
	_presenter.speed = 1.0 + fmod(_presenter.speed, 3.0)
	_hints.set_setting("hero_speed", _presenter.speed)
	_update_status()


func _save(offer_pending: bool) -> void:
	if autosave:
		RunSave.write(save_path, _run, _log, offer_pending)


func _on_copy_log() -> void:
	DisplayServer.clipboard_set(JSON.stringify(_log.to_dict()))


## The run's closing card: how far it got, the upgrades, and who hurt the boss most.
func _show_summary() -> void:
	var lines: PackedStringArray = []
	if _outcome == Run.Outcome.RUN_WON:
		lines.append("Run won! All %d fights cleared." % _run.encounter_count())
	else:
		lines.append("Defeated in fight %d of %d." % [_encounter_number, _run.encounter_count()])
	var names: PackedStringArray = []
	for upgrade: UpgradeDef in _run.upgrades:
		names.append(upgrade.display_name)
	lines.append("Upgrades: %s." % (", ".join(names) if not names.is_empty() else "none"))
	var deadliest: String = _log.deadliest_class()
	if deadliest != "" and deadliest != "burning":
		lines.append("The %s hurt you most. Deal with it first next time." % deadliest.capitalize())
	lines.append("Seed %d, build %s." % [_run.run_seed, _log.version])
	_summary.show_run("\n".join(lines))


## Plays every hero turn up to the boss's next one. Each hero decides with the board as it
## stands (HeroAI); with the AI off they simply pass.
func _pass_hero_turns(events: Array[BattleEvent]) -> void:
	while _state.winner() == Team.NONE and _state.active().team != Team.BOSS:
		if _hero_ai:
			events.append_array(HeroAI.play_turn(_state, _ai_rng))
		else:
			events.append_array(Rules.apply(_state, EndTurnCommand.create(_state.active().id)))


func _lock_and_play(events: Array[BattleEvent]) -> void:
	_log.observe(_state, events)
	_input_state = InputState.LOCKED
	_preview_path = []
	_clear_highlights()
	_update_status()
	_presenter.play(events)


func _on_presenter_finished() -> void:
	_ability = null
	_hero_turns_playing = false
	if _state.winner() != Team.NONE:
		_over = true
		_log.end_encounter(_state)
		_log.last_battle = BattleRecord.capture(_log.version, _setup, _state).to_dict()
		_outcome = _run.record_result(_state)
		_last_taken = null
		if _outcome == Run.Outcome.CONTINUE:
			_show_offer(_run.offer())
			_save(true)
		else:
			_log.outcome = "won" if _outcome == Run.Outcome.RUN_WON else "lost in fight %d" % _encounter_number
			if autosave:
				RunSave.clear(save_path)
			_show_summary()
		_input_state = InputState.LOCKED
		_show_windups()
		_update_status()
		return
	_input_state = InputState.IDLE
	_turn_start_hints()
	_show_reach()


## Once-only hints for what the boss faces as its turn starts, one at a time.
func _turn_start_hints() -> void:
	if _any_windup():
		_note_hint(&"windup")
	if _state.unit(BOSS_ID).statuses.has(Status.TAUNTED):
		_note_hint(&"taunted")
	if _heroes_adjacent():
		_note_hint(&"clump")
	if TurnStrip.resolve_text(_state) != "":
		_note_hint(&"resolve")
	_note_hint(&"hero_tap")


## Shows a once-only hint unless another is already showing (that one waits for next time).
func _note_hint(id: StringName) -> void:
	if _once_hint == "" or id == &"offer":
		var text: String = _hints.once(id)
		if text != "":
			_once_hint = text


func _heroes_adjacent() -> bool:
	var heroes: Array[UnitState] = _state.living(Team.HERO)
	for first: int in heroes.size():
		for second: int in range(first + 1, heroes.size()):
			if Grid.distance(heroes[first].pos, heroes[second].pos) <= 1:
				return true
	return false


func _cancel_preview() -> void:
	_ability = null
	_preview_path = []
	_input_state = InputState.IDLE
	_show_reach()


func _show_reach() -> void:
	_clear_highlights()
	_show_windups()
	var reach: Array[Vector2i] = []
	reach.assign(Rules.reachable_tiles(_state, BOSS_ID).keys())
	_board_view.show_tiles(LAYER_REACH, reach, REACH_COLOR)
	_update_status()


## Lights every tile a hero has marked, until that hero's next turn resolves or cancels it, and
## every tile of burning ground.
func _show_windups() -> void:
	var marked: Array[Vector2i] = []
	for unit: UnitState in _state.units:
		if unit.is_alive():
			marked.append_array(unit.windup_tiles)
	var burning: Array[Vector2i] = []
	burning.assign(_state.ground.keys())
	if _state.winner() != Team.NONE:
		marked = []
		burning = []
	_board_view.show_tiles(LAYER_WINDUP, marked, WINDUP_COLOR)
	_board_view.show_tiles(LAYER_GROUND, burning, GROUND_COLOR)


func _any_windup() -> bool:
	for unit: UnitState in _state.units:
		if unit.is_alive() and unit.has_windup():
			return true
	return false


func _clear_highlights() -> void:
	for layer: StringName in [LAYER_REACH, LAYER_PATH, LAYER_TARGETS, LAYER_AREA, LAYER_THREAT]:
		_board_view.clear_tiles(layer)


func _update_status() -> void:
	var boss: UnitState = _state.unit(BOSS_ID)
	_header.text = "Fight %d/%d   Round %d" % [
		_encounter_number, _run.encounter_count(), _state.round_number]
	_ap_pips.set_ap(boss.ap.current, boss.ap.maximum, boss.ap.per_turn, _previewed_cost(boss))
	_steps_label.text = "AP %d/%d" % [boss.ap.current, boss.ap.maximum]
	if boss.ap.move_pool > 0:
		_steps_label.text += "  +%d free steps" % boss.ap.move_pool
	var text: String = _hint(boss)
	if _once_hint != "" and _tooltip == "" and _inspected < 0:
		text += "\n" + _once_hint
	_status.text = text
	_turn_strip.show_order(_state, BOSS_ID)
	_speed_button.text = "%dx" % roundi(_presenter.speed)
	var locked: bool = _input_state == InputState.LOCKED
	_cancel_button.disabled = _input_state == InputState.IDLE or locked
	_end_turn_button.disabled = (locked and not _over) or not _offer.is_empty()
	_end_turn_button.text = _end_turn_text()
	if _confirm_end:
		_end_turn_button.text = "Lose %d AP?" % boss.ap.wasted_if_ended()
	for ability: AbilityDef in boss.def.abilities:
		var button: Button = _ability_buttons[ability.id]
		var cooldown: int = boss.cooldowns.get(ability.id, 0)
		var cost_text: String = "CD %d" % cooldown if cooldown > 0 else "%d AP" % ability.ap_cost
		button.text = "%s\n%s" % [ability.display_name, cost_text]
		button.disabled = locked or cooldown > 0 or not boss.ap.can_afford(ability.ap_cost)
		button.theme_type_variation = &"ArmedButton" if ability == _ability else &""


## The AP the current preview would spend, for the amber pips.
func _previewed_cost(boss: UnitState) -> int:
	match _input_state:
		InputState.MOVE_PREVIEW:
			return boss.ap.move_cost(_preview_path.size(), boss.move_rate())
		InputState.TARGETING, InputState.CAST_PREVIEW:
			return _ability.ap_cost if _ability != null else 0
	return 0


## Puts an icon on a HUD button, above its text. No icon: the button stays text-only.
static func _dress_button(button: Button, icon: Texture2D, icon_size: int = 44) -> void:
	if icon == null:
		return
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", icon_size)


## The line under the AP readout: what the player can do or is about to do.
func _hint(boss: UnitState) -> String:
	if not _offer.is_empty() and not _over:
		return "Choose an upgrade, then fight %d begins." % _encounter_number
	match _winner_name():
		"boss":
			if _outcome == Run.Outcome.RUN_WON:
				return "Run won! All %d fights cleared." % _run.encounter_count()
			if not _offer.is_empty():
				return "Victory! Choose an upgrade."
			var taken: String = " Took %s." % _last_taken.display_name if _last_taken != null else ""
			return "Victory!%s The Archmage heals to %d/%d." % [taken, _run.boss_hp, _run.boss_max_hp(boss_def)]
		"heroes":
			return "Defeat in fight %d. The run is over." % _encounter_number
	if _hero_turns_playing:
		return "Heroes are acting. Tap the board to skip."
	if _tooltip != "":
		return _tooltip
	if _inspected >= 0:
		return _info_card(_state.unit(_inspected))
	if _confirm_end:
		return "You would lose %d AP (only 2 carry over). Tap again to end the turn." \
			% boss.ap.wasted_if_ended()
	match _input_state:
		InputState.MOVE_PREVIEW:
			var cost: int = boss.ap.move_cost(_preview_path.size(), boss.move_rate())
			return "Move %d steps for %d AP. Tap again to go." % [_preview_path.size(), cost]
		InputState.TARGETING:
			return "%s: pick a target." % _ability.display_name
		InputState.CAST_PREVIEW:
			return "%s: %s Tap again to cast." % [_ability.display_name, _cast_summary()]
	if _any_windup():
		return "Red tiles are hit on that hero's next turn. Step off, or push or stun the hero."
	return "Tap a violet tile to move, or pick a spell."


## The tapped hero's card: health, shield, statuses, wind-up and what the yellow tiles mean.
func _info_card(hero: UnitState) -> String:
	var title: String = hero.def.display_name
	if hero.def.trait_name != "":
		title += " (%s)" % hero.def.trait_name
	var parts: PackedStringArray = ["%s %d/%d" % [title, hero.hp, hero.def.max_hp]]
	if hero.shield > 0:
		parts.append("shield %d" % hero.shield)
	for status: StringName in hero.statuses:
		parts.append("%s %d" % [String(status).capitalize(), hero.statuses[status]])
	if hero.has_windup():
		parts.append("winding up %s" % hero.ability(hero.windup_ability).display_name)
	for status: StringName in hero.immune:
		parts.append("immune to %s" % String(status).capitalize())
	return "%s. Yellow: where it can hit next turn." % ", ".join(parts)


## Who the previewed cast would hit, read from the rules' own preview of the command.
func _cast_summary() -> String:
	var preview: Array[BattleEvent] = Rules.preview(
		_state, CastCommand.create(BOSS_ID, _ability.id, _cast_target))
	var hit: PackedStringArray = []
	var pushed: PackedStringArray = []
	for event: BattleEvent in preview:
		var who: String = _state.unit(event.unit_id).def.display_name if event.unit_id >= 0 else ""
		if event.kind == BattleEvent.Kind.DAMAGE:
			hit.append("%s -%d" % [who, event.amount])
		elif event.kind == BattleEvent.Kind.UNIT_PUSHED:
			pushed.append("%s moved %d" % [who, event.amount])
		elif event.kind == BattleEvent.Kind.SHIELD_CHANGED and event.amount < 0:
			hit.append("%s shield %d" % [who, event.amount])
		elif event.kind == BattleEvent.Kind.STATUS_RESISTED:
			pushed.append("%s resists %s" % [who, String(event.ref).capitalize()])
		elif event.kind == BattleEvent.Kind.AP_CHANGED and event.amount > 0:
			pushed.append("+%d AP" % event.amount)
		elif event.kind == BattleEvent.Kind.WINDUP_CANCELLED:
			pushed.append("%s's wind-up cancelled" % who)
	if hit.is_empty() and pushed.is_empty():
		return "No one is hit." if not _ability.effects.is_empty() and not _has_teleport() else ""
	var parts: PackedStringArray = []
	if not hit.is_empty():
		parts.append("Hits " + ", ".join(hit) + ".")
	if not pushed.is_empty():
		parts.append(", ".join(pushed) + ".")
	return " ".join(parts)


func _has_teleport() -> bool:
	for effect: EffectDef in _ability.effects:
		if effect.kind == EffectDef.Kind.TELEPORT:
			return true
	return false


func _end_turn_text() -> String:
	if not _over:
		return "End turn"
	return "Next fight" if _outcome == Run.Outcome.CONTINUE else "New run"


func _winner_name() -> String:
	match _state.winner():
		Team.BOSS:
			return "boss"
		Team.HERO:
			return "heroes"
	return ""


func _build_ability_buttons() -> void:
	for ability: AbilityDef in boss_def.abilities:
		var button := Button.new()
		button.name = "Ability_%s" % ability.id
		button.custom_minimum_size = Vector2(0, 132)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 18)
		_dress_button(button, ability.icon, 60)
		button.pressed.connect(_on_ability_pressed.bind(ability.id))
		button.gui_input.connect(_on_ability_gui_input.bind(ability.id))
		_ability_row.add_child(button)
		_ability_buttons[ability.id] = button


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


func _on_hold_elapsed(token: int) -> void:
	if token != _hold_token or _held == &"":
		return
	var ability: AbilityDef = _state.unit(BOSS_ID).ability(_held)
	_dismiss_info()
	_tooltip = AbilityText.describe(ability, _run.upgrades)
	_swallow_press = true
	_update_status()


func _end_swallow() -> void:
	_swallow_press = false


func _spawn_view(unit: UnitState) -> void:
	var view := UnitView.new()
	view.setup(unit.id, unit.def.color, unit.def.max_hp, unit.def.trait_name != "")
	view.set_shield(unit.shield)
	_board_view.add_child(view)
	view.position = _board_view.cell_to_world(unit.pos)
	_presenter.register(view)


## The board cell under a window position, or null if the ray misses the floor or the board.
func _cell_at_screen(screen: Vector2) -> Variant:
	var origin: Vector3 = _camera.project_ray_origin(screen)
	var direction: Vector3 = _camera.project_ray_normal(screen)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
	if hit == null:
		return null
	var cell: Vector2i = _board_view.world_to_cell(hit as Vector3)
	return cell if board.in_bounds(cell) else null


func _frame_camera() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = viewport_size.x / maxf(viewport_size.y, 1.0)
	var height: float = maxf(viewport_size.y, 1.0)
	var bottom: float = -(%ActionBar as Control).offset_top
	_camera.frame(_board_view.centre(), _board_view.board_size(), BoardView.WALL_HEIGHT, aspect,
		HUD_TOP_RESERVE / height, bottom / height)
