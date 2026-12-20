class_name Battle
extends Node3D
## Battle scene root. Owns the BattleState, turns taps and HUD presses into commands for the
## rules in scripts/core, and hands the resulting events to the presenter to animate. It holds
## no rules itself: what is reachable, what a spell can target and what a command does all come
## from Rules and Targeting. What the screen shows is BattleHud's job; Battle tells it what to
## show through a BattleHud.Model.
##
## Input, always "preview, then tap again to commit":
##   move:  tap a violet tile to see the walk and its AP cost, tap it again to go.
##   spell: press its button, tap a lit target to see the area and who it would hit, tap it
##          again to cast. Self spells preview at once; press the button again to cast.
## Tapping anywhere that is not a target, or pressing Cancel, backs out. Moves can be undone
## until a spell is cast or the turn ends.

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
const THREAT_COLOR: Color = Color(1.0, 0.75, 0.10, 0.55)
## End turn asks first when more AP than this would be lost.
## TODO(review): asks every turn it applies, not once per run; see DECISIONS_TO_REVIEW.md.
const WASTE_WARNING: int = 2
const REACH_COLOR: Color = Color(0.60, 0.30, 1.0, 0.28)
const PATH_COLOR: Color = Color(0.80, 0.92, 1.0, 0.75)
const TARGET_COLOR: Color = Color(0.75, 0.92, 1.0, 0.45)
const AREA_COLOR: Color = Color(1.0, 0.45, 0.20, 0.65)
const WINDUP_COLOR: Color = Color(0.90, 0.12, 0.10, 0.75)
const GROUND_COLOR: Color = Color(1.0, 0.30, 0.0, 0.8)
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
## Show the Guild notice before each fight. Off by default so scenarios that load this scene
## directly start on the board; the main scene turns it on.
@export var show_notices: bool = false
## The HUD's button and status icons. Empty slots fall back to text (see art/icons/README.md).
@export var ui_icons: UiIcons
## Begin the run once the room is built. Off: the main scene builds the battle behind the title
## (drawn once, BattleWarmup) and calls `start` on the tap.
@export var start_on_ready: bool = true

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
## The hero whose info card and threat range are showing, or -1. It glows, and so does its
## turn-strip chip (`_set_inspected`).
var _inspected: int = -1
## Whose turn is playing out on screen, while events play (-1: the state's active unit).
var _shown_acting: int = -1
var _hints: HintBook
## A once-only hint, shown under the regular one until the boss next acts.
var _once_hint: String = ""
## End turn was pressed once with AP to lose; the next press ends the turn.
var _confirm_end: bool = false
var _tooltip: String = ""
var _log: RunLog
## The run as it stood when this fight began: the setup half of its BattleRecord.
var _setup: Dictionary = {}
## True while the events being played include the heroes' turns (after End turn).
var _hero_turns_playing: bool = false
## Snapshots from before each move this turn, newest last: {"state", "log"}. Emptied by a cast,
## End turn and a new fight, because those reveal or change things a move cannot take back.
var _undo: Array[Dictionary] = []
## The player's screen shake and vibration settings.
var _feel: Feel
## What the aimed spell would do to each unit (Feel.hit_preview), while one is aimed.
var _hit_preview: Dictionary = {}
## Why the latest tap was refused ("Need 3 AP", "Out of reach"), for traces.
var _refused: String = ""
## The upgrade just taken: its spell's button flashes once the next fight is on screen.
var _fresh_upgrade: UpgradeDef
var _grade: ScreenGrade
## What the fallen dropped, left lying where they fell, all run long.
var _trophies: Trophies
var _fade: ScreenFade
var _warmup: Node3D  # the warm-up figures, until `start`

@onready var _board_view: BoardView = %BoardView
@onready var _camera: BoardCamera = %Camera
@onready var _hud: BattleHud = %UiRoot
@onready var _hud_layer: CanvasLayer = $Hud


func _ready() -> void:
	if board == null:
		push_error("Battle has no BoardDef assigned")
		board = BoardDef.new()
	if boss_def == null:
		push_error("Battle has no boss UnitDef assigned")
		boss_def = UnitDef.new()
	if run_def == null:
		push_error("Battle has no RunDef assigned")
		run_def = RunDef.new()
	if ui_icons == null:
		ui_icons = UiIcons.new()
	_board_view.show_board(board)
	_trophies = Trophies.new()
	_board_view.add_child(_trophies)
	_presenter = EventPresenter.new()
	_presenter.setup(_board_view, _camera)
	_presenter.boss_id = BOSS_ID
	_presenter.finished.connect(_on_presenter_finished)
	_presenter.turn_shown.connect(_on_turn_shown)
	add_child(_presenter)
	_board_view.pulse(LAYER_WINDUP, true)
	_grade = ScreenGrade.new()
	add_child(_grade)
	_fade = ScreenFade.new()
	add_child(_fade)
	_hud.setup(boss_def.abilities, ui_icons)
	_hud.ability_pressed.connect(_on_ability_pressed)
	_hud.ability_held.connect(_on_ability_held)
	_hud.cancel_pressed.connect(_on_cancel_pressed)
	_hud.end_turn_pressed.connect(_on_end_turn_pressed)
	_hud.speed_pressed.connect(_on_speed_pressed)
	_hud.upgrade_chosen.connect(_on_upgrade_chosen)
	_hud.copy_log_pressed.connect(_on_copy_log)
	_hud.notice_closed.connect(_on_notice_closed)
	_hud.ability_refused.connect(_on_ability_refused)
	_hud.turn_strip().unit_tapped.connect(_on_strip_tapped)
	_hud.layout_changed.connect(_frame_camera)
	_presenter.banner_shown.connect(_hud.banner.show_text)
	_presenter.callout_shown.connect(func(text: String) -> void: _hud.banner.stamp(text, SpellFx.GOLD))
	_presenter.outcome_shown.connect(_on_outcome_shown)
	_presenter.speech_shown.connect(_hud.subtitle.say)
	ButtonFx.watch(self)
	_frame_camera()
	if start_on_ready:
		start()
		return
	_warmup = BattleWarmup.show(_board_view, board, boss_def, run_def, ui_icons, _grade)
	_hud_layer.visible = false  # the title is over the board; the HUD would draw over the title


## Begins the run: `resume_run` if set, else a new one from `rng_seed`. Reads the settings now.
func start() -> void:
	BattleWarmup.clear(_board_view, _warmup, _grade)  # once: it is freed
	_hud_layer.visible = true
	_hints = HintBook.new(hints_path)
	_run = resume_run if resume_run != null else Run.new(run_def, boss_def, rng_seed, _hints.setting("legends", []))
	_log = resume_log if resume_log != null else RunLog.new(BuildInfo.version(), _run.run_seed)
	_presenter.barks = Barks.new(run_def.lore)
	_presenter.speed = clampf(float(_hints.setting("hero_speed", 1.0)), 1.0, 3.0)
	_feel = GameSounds.configure(Feel.from_settings(_hints))  # after the title's tap
	_presenter.feel = _feel
	_camera.shake_enabled = _feel.shake
	if resume_offer:
		# Reloaded while choosing an upgrade: the pick comes first, then the fight it was for.
		_begin_encounter(false)
		_input_state = InputState.LOCKED
		_clear_highlights()
		_show_offer(_run.offer(), "Choose before fight %d begins." % _encounter_number)
		_save(true)
		_update_status()
		return
	_begin_encounter()


## Starts the run's current encounter (or `party_override`, for staging): fresh views, a fresh
## battle with the boss at its carried-over health, and the heroes' opening turns.
func _begin_encounter(with_notice: bool = true, party_override: Array[UnitDef] = []) -> void:
	_presenter.clear()
	_grade.reset()
	_hud.banner.hide_now()
	_hud.subtitle.hide_now()
	_frame_camera()
	_over = false
	_ability = null
	_preview_path = []
	_set_inspected(-1)
	_undo.clear()
	_encounter_number = _run.index + 1
	_setup = _run.to_dict()
	_state = _run.new_battle(board, boss_def, party_override)
	_hud.set_abilities(_state.unit(BOSS_ID).def.abilities)  # with this run's upgrades
	_ai_rng = _run.stream("ai")
	var opening: Array[BattleEvent] = Rules.begin(_state)
	_log.begin_encounter(_encounter_number, _state)
	_pass_hero_turns(opening)
	_log.observe(_state, opening)
	_save(false)
	var abilities: Dictionary = {}
	for unit: UnitState in _state.units:
		_spawn_view(unit)
		_presenter.sync(unit)
		if unit.hero_name != "":
			_presenter.heroes[unit.id] = {
				"title": BattleText.hero_title(unit), "name": unit.hero_name, "legend": unit.legend_fight > 0}
		for ability: AbilityDef in unit.def.abilities:
			abilities[ability.id] = ability
	_presenter.set_abilities(abilities)
	_trophies.show_fallen(_log.fallen, _board_view.cell_to_world)
	_input_state = InputState.IDLE
	if with_notice and show_notices:
		var notice: PackedStringArray = BattleText.notice(
			_encounter_number, _run.encounter_count(), _state.living(Team.HERO))
		_hud.show_notice(notice[0], notice[1])
		_presenter.stage_entrance(_state.living(Team.HERO), board)
	_show_reach()


## What scenario traces and the dev bridge record at each step.
func debug_state() -> Dictionary:
	var boss: UnitState = _state.unit(BOSS_ID)
	var units: Array = BattleTrace.units(_state)
	for unit: Dictionary in units:
		unit["label"] = _presenter.label_of(unit["id"])
	var strip: TurnStrip = _hud.turn_strip()
	return {
		"board": BattleTrace.board(board),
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
		"turn_strip": strip.chip_texts(),
		"strip_acting": strip.acting_id,
		"strip_selected": strip.selected_id,
		"glowing": _presenter.highlighted(),
		"faded": _board_view.occluders().faded().map(func(cell: Vector2i) -> Array: return [cell.x, cell.y]),
		"ground": _state.ground.keys().map(func(t: Vector2i) -> Array: return [t.x, t.y]),
		"input_state": InputState.keys()[_input_state],
		"preview": _preview_path.map(func(t: Vector2i) -> Array: return [t.x, t.y]),
		"selected_ability": String(_ability.id) if _ability != null else "",
		"cast_target": [_cast_target.x, _cast_target.y] if _input_state == InputState.CAST_PREVIEW else [],
		"winner": _winner_name(),
		"hint": _hud.text(),
		"encounter": _encounter_number,
		"encounters": _run.encounter_count(),
		"boss_carry": _run.boss_hp,
		"over": _over,
		"summary": _hud.summary_text(),
		"notice": _hud.notice_text(),
		"picking": _hud.picking(),
		"selected_upgrade": String(_hud.selected_upgrade()),
		"undo": _undo.size(),
		"landscape": _hud.landscape(),
		"log": _log.to_dict(),
		"windups": BattleTrace.windups(_state),
		"offer": _offer.map(func(u: UpgradeDef) -> String: return String(u.id)),
		"upgrades": _run.upgrades.map(func(u: UpgradeDef) -> String: return String(u.id)),
		"run_outcome": Run.Outcome.keys()[_outcome] if _over else "",
		"animating": _presenter.playing or _fade.fading(),
		"speed": _presenter.speed,
		"cues": _presenter.cues.duplicate(),
		"banner": _hud.banner.text(),
		"charging": BattleTrace.charging(_state),
		"feel": {"shake": _feel.shake, "vibration": _feel.vibration, "sound": _feel.sound, "music": _feel.music,
			"mood": String(GameSounds.music_mood())},
		"hit_preview": _preview_texts(),
		"refused": _refused,
		"tethers": _presenter.tethers(),
		"waiting_to_enter": _presenter.waiting_to_enter(),
		"gate_down": _board_view.gate_down(),
		"grade": _grade.state(),
		"effects": _effects_shown(),
		"subtitle": _hud.subtitle.text(),
		"trophies": _trophies.shown().size(),
		"legends": _run.legends.duplicate(true),
	}


## What each unit's health bar previews right now, by unit id (only those with something).
func _preview_texts() -> Dictionary:
	var texts: Dictionary = {}
	for unit: UnitState in _state.units:
		var text: String = _presenter.preview_text(unit.id)
		if text != "":
			texts[str(unit.id)] = text
	return texts


## The status looks on the board, by unit id (only units showing any).
func _effects_shown() -> Dictionary:
	var shown: Dictionary = {}
	for unit: UnitState in _state.units:
		var effects: Array[String] = _presenter.effects_of(unit.id)
		if not effects.is_empty():
			shown[str(unit.id)] = effects
	return shown


## Window-pixel size and centre of each visible button, so scenarios can tap them and check
## they are big enough for a finger. Spell buttons are keyed "Ability_<id>".
func debug_buttons() -> Dictionary:
	return _hud.debug_buttons()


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
	_begin_encounter(false, party)


## Test hook: jump the run to encounter `encounter_index` (0-based) with these upgrade ids
## taken, and start it, so a scenario can stage the finale or a late build.
func debug_jump(encounter_index: int, upgrade_ids: Array) -> void:
	_run.index = encounter_index
	for upgrade_id: String in upgrade_ids:
		_run.take(load("res://data/upgrades/%s.tres" % upgrade_id))
	_begin_encounter(false)


## Test hook: jump the battle's round counter (Resolve and its counter read it).
func debug_set_round(round_number: int) -> void:
	_state.round_number = round_number
	_update_status()


## Test hook: forget every once-only hint, so a scenario sees them fresh.
func debug_reset_hints() -> void:
	_hints.reset()
	_once_hint = ""


## Test hook: forgets the legends a past run left, and starts this run again without them.
func debug_forget_legends() -> void:
	_hints.set_setting("legends", [])
	_run = Run.new(run_def, boss_def, _run.run_seed)
	_log = RunLog.new(BuildInfo.version(), _run.run_seed)
	_begin_encounter(false)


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
	_presenter.sync(unit)
	_undo.clear()
	_cancel_preview()


## Test hook: give a unit a status, bypassing the rules (status icons, staging).
## Test hook: `unit_id` has declared `ability_id` at (x, y), as if on its last turn.
func debug_windup(unit_id: int, ability_id: String, x: int, y: int) -> void:
	var unit: UnitState = _state.unit(unit_id)
	var ability: AbilityDef = unit.ability(StringName(ability_id))
	unit.windup_ability = ability.id
	unit.windup_target = Vector2i(x, y)
	unit.windup_tiles = Targeting.area(_state, unit, ability, Vector2i(x, y))
	_presenter.sync(unit)
	_show_reach()


## `source`: who caused it (for Taunt, the unit taunting).
func debug_add_status(unit_id: int, status: String, turns: int, source: int = -1) -> void:
	_state.unit(unit_id).statuses[StringName(status)] = turns
	if StringName(status) == Status.TAUNTED:
		_state.unit(unit_id).taunter = source
	_presenter.sync(_state.unit(unit_id))
	_update_status()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if _state == null or button == null or button.button_index != MOUSE_BUTTON_LEFT or button.pressed:
		return
	if button.is_canceled():
		return  # Safari took the touch for a gesture: not a tap
	if _presenter.playing:
		_presenter.skip()  # a tap while turns play out skips to the end
		return
	var cell: Variant = TapAim.cell_at(_camera, _board_view, board, button.position)
	if _input_state in [InputState.TARGETING, InputState.CAST_PREVIEW]:  # aim assist: see TapAim
		var targets: Array[Vector2i] = Targeting.valid_targets(_state, _state.unit(BOSS_ID), _ability)
		cell = TapAim.aim(_camera, _board_view, button.position, targets, _occupied, cell)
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
	GameSounds.play(&"select")
	_cancel_preview()
	_set_inspected(hero.id)
	_board_view.clear_tiles(LAYER_REACH)
	_board_view.show_tiles(LAYER_THREAT, Threat.tiles(_state, hero.id), THREAT_COLOR, BoardView.Pattern.OUTLINE)
	_update_status()


## Clears the info card, the tooltip and a pending End turn confirmation.
func _dismiss_info() -> void:
	_set_inspected(-1)
	_tooltip = ""
	_confirm_end = false
	_board_view.clear_tiles(LAYER_THREAT)


func _on_move_tapped(cell: Vector2i) -> void:
	if not Rules.reachable_tiles(_state, BOSS_ID).has(cell):
		if _input_state == InputState.IDLE and cell != _state.unit(BOSS_ID).pos:
			_refuse_tile(cell)
		_cancel_preview()
		return
	if _input_state == InputState.MOVE_PREVIEW and cell == _preview_target:
		_confirm_move()
		return
	_preview_target = cell
	_preview_path = Rules.path_for(_state, BOSS_ID, cell)
	_input_state = InputState.MOVE_PREVIEW
	GameSounds.play(&"tap_tile")
	_board_view.show_tiles(LAYER_PATH, _preview_path, PATH_COLOR)
	_update_status()


## A tap on a tile the boss cannot walk to, with nothing to back out of: a red cross and a buzz,
## so the tap was clearly heard.
func _refuse_tile(cell: Vector2i) -> void:
	_refused = "Out of reach" if not board.blocks_move(cell) else "Blocked"
	SpellFx.cross(_board_view, _board_view.cell_to_world(cell))
	_feel.buzz(20, &"deny")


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
	if _input_state == InputState.LOCKED:
		return
	_dismiss_info()
	var ability: AbilityDef = _state.unit(BOSS_ID).ability(ability_id)
	if ability == _ability and _input_state == InputState.CAST_PREVIEW:
		_confirm_cast()
		return
	_ability = ability
	_preview_path = []
	_input_state = InputState.TARGETING
	GameSounds.play(&"arm")
	_clear_highlights()
	var boss: UnitState = _state.unit(BOSS_ID)
	if ability.shape == AbilityDef.Shape.SELF:
		_preview_cast(boss.pos)
		return
	_board_view.show_tiles(LAYER_TARGETS, Targeting.valid_targets(_state, boss, ability), TARGET_COLOR)
	_update_status()


## A long press on a spell: its full description in the hint panel.
func _on_ability_held(ability_id: StringName) -> void:
	var ability: AbilityDef = _state.unit(BOSS_ID).ability(ability_id)
	_dismiss_info()
	_tooltip = AbilityText.describe(ability, _run.upgrades)
	_update_status()


func _preview_cast(target: Vector2i) -> void:
	_cast_target = target
	_input_state = InputState.CAST_PREVIEW
	GameSounds.play(&"aim")
	var boss: UnitState = _state.unit(BOSS_ID)
	_board_view.show_tiles(LAYER_AREA, Targeting.area(_state, boss, _ability, target), AREA_COLOR)
	_hit_preview = Feel.hit_preview(Rules.preview(_state, CastCommand.create(BOSS_ID, _ability.id, target)))
	_presenter.preview_hits(_hit_preview)
	_update_status()


## The notice is dismissed: the heroes file in, and a fresh upgrade's spell flashes.
func _on_notice_closed() -> void:
	_presenter.enter()
	_flash_fresh_upgrade()
	_update_status()


## A spell that cannot be cast now was tapped: say why, wiggle it and buzz.
func _on_ability_refused(ability_id: StringName) -> void:
	if _input_state == InputState.LOCKED:
		return
	var ability: AbilityDef = _state.unit(BOSS_ID).ability(ability_id)
	var cooldown: int = _state.unit(BOSS_ID).cooldowns.get(ability_id, 0)
	if cooldown > 0:
		_refused = "%s recharges in %d turn%s." % [ability.display_name, cooldown, "" if cooldown == 1 else "s"]
	else:
		_refused = "%s needs %d AP; you have %d." % [
			ability.display_name, ability.ap_cost, _state.unit(BOSS_ID).ap.current]
	_dismiss_info()
	_tooltip = _refused
	ButtonFx.wiggle(_hud.ability_button(ability_id))
	_feel.buzz(25)
	_update_status()


## The fight is decided: stamp the result, and on a defeat drain the colour.
func _on_outcome_shown(text: String, won: bool) -> void:
	_hud.banner.stamp(text, SpellFx.GOLD if won else SpellFx.REFUSED, true)
	if not won:
		_grade.drain()


func _flash_fresh_upgrade() -> void:
	if _fresh_upgrade == null:
		return
	for ability: AbilityDef in _state.unit(BOSS_ID).def.abilities:
		var changed: bool = ability.id == _fresh_upgrade.attaches_to \
			or (_fresh_upgrade.attaches_to_tag != &"" and ability.tags.has(_fresh_upgrade.attaches_to_tag))
		var button: Button = _hud.ability_button(ability.id)
		if changed and button != null:
			ButtonFx.flash(button)
	_fresh_upgrade = null


func _confirm_move() -> void:
	_once_hint = ""
	_undo.append({"state": _state.clone(), "log": _log.to_dict()})
	_feel.buzz(12)
	var events: Array[BattleEvent] = Rules.apply(_state, MoveCommand.create(BOSS_ID, _preview_path))
	_lock_and_play(events)


func _confirm_cast() -> void:
	_once_hint = ""
	_undo.clear()
	_feel.buzz(18)
	var command := CastCommand.create(BOSS_ID, _ability.id, _cast_target)
	var events: Array[BattleEvent] = Rules.apply(_state, command)
	_lock_and_play(events)


## Cancel backs out of a preview; with nothing previewed it undoes the last move instead.
func _on_cancel_pressed() -> void:
	GameSounds.play(&"cancel" if _input_state != InputState.IDLE or _undo.is_empty() else &"undo")
	if _input_state == InputState.IDLE and not _undo.is_empty():
		_undo_move()
		return
	_cancel_preview()


## Puts the battle back as it was before the last move: positions, AP, anything walked into.
func _undo_move() -> void:
	var snapshot: Dictionary = _undo.pop_back()
	_state = snapshot["state"]
	_log = RunLog.from_dict(snapshot["log"])
	_dismiss_info()
	for unit: UnitState in _state.units:
		_presenter.sync(unit)
	_check_views()
	_cancel_preview()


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
		GameSounds.play(&"warn")
		_update_status()
		return
	_dismiss_info()
	_once_hint = ""
	_undo.clear()
	if boss.ap.current > 0:
		_note_hint(&"ap_left")
	_log.note_end_turn(boss.ap.current)
	GameSounds.play(&"end_turn")
	var events: Array[BattleEvent] = Rules.apply(_state, EndTurnCommand.create(BOSS_ID))
	_pass_hero_turns(events)
	_hero_turns_playing = true
	_lock_and_play(events)


## The upgrade pick over the board (nothing happens if there is nothing to offer).
func _show_offer(offer: Array[UpgradeDef], heading: String) -> void:
	_offer = offer
	if offer.is_empty():
		return
	_note_hint(&"offer")
	_hud.banner.hide_now()  # the pick's own heading says "Victory!"
	_hud.show_pick(offer, boss_def, _run.upgrades, heading)


func _on_upgrade_chosen(upgrade: UpgradeDef) -> void:
	_fresh_upgrade = upgrade
	_log.note_offer(_offer, upgrade)
	_run.take(upgrade)
	_offer = []
	_hud.hide_pick()
	_save(false)
	if _over:
		_advance_run()
	else:
		# A resumed pick: build the fight it was waiting on again so the upgrade is in it. The
		# seed's streams make it the same party and the same opening.
		_begin_encounter()
	if not _hud.notice_showing():
		_flash_fresh_upgrade()
	_update_status()


## After a result: on to the next encounter, or a brand new run if this one is finished.
func _advance_run() -> void:
	_offer = []
	_hud.hide_pick()
	_hud.hide_summary()
	if _outcome != Run.Outcome.CONTINUE:
		_run = Run.new(run_def, boss_def, _run.run_seed + 1, _hints.setting("legends", []))
		_log = RunLog.new(BuildInfo.version(), _run.run_seed)
	_fade.reveal()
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
	var won: bool = _outcome == Run.Outcome.RUN_WON
	var survivors: Array[Dictionary] = Run.survivors_of(_state, _encounter_number)  # none after a win
	_hud.banner.hide_now()
	_hud.subtitle.hide_now()
	_hud.show_summary(BattleText.run_summary(
		_run, _log, won, _encounter_number, survivors, _quip(Barks.VICTORY if won else Barks.DEFEAT)))


## Plays every hero turn up to the boss's next one. Each hero decides with the board as it
## stands (HeroAI); with the AI off they simply pass.
func _pass_hero_turns(events: Array[BattleEvent]) -> void:
	while _state.winner() == Team.NONE and _state.active().team != Team.BOSS:
		if _hero_ai:
			events.append_array(HeroAI.play_turn(_state, _ai_rng))
		else:
			events.append_array(Rules.apply(_state, EndTurnCommand.create(_state.active().id)))


## Makes `unit_id` (-1: nobody) the inspected hero: it glows on the board and on the strip.
func _set_inspected(unit_id: int) -> void:
	_inspected = unit_id
	_presenter.highlight(unit_id)
	_hud.turn_strip().set_selected(unit_id)


## A turn-strip chip was tapped: the same as tapping that unit on the board.
func _on_strip_tapped(unit_id: int) -> void:
	var unit: UnitState = _state.unit(unit_id)
	if _presenter.playing:
		_presenter.skip()
	elif unit != null and unit.is_alive():
		_on_cell_tapped(unit.pos)


func _on_turn_shown(unit_id: int) -> void:
	_shown_acting = unit_id
	_update_status()


func _lock_and_play(events: Array[BattleEvent]) -> void:
	_shown_acting = -1
	_log.observe(_state, events)
	_input_state = InputState.LOCKED
	_preview_path = []
	_clear_highlights()
	_update_status()
	_presenter.play(events)


func _on_presenter_finished() -> void:
	_ability = null
	_hero_turns_playing = false
	_check_views()
	_trophies.show_fallen(_log.fallen, _board_view.cell_to_world)
	if _state.winner() != Team.NONE:
		_over = true
		_undo.clear()
		_log.end_encounter(_state)
		_log.last_battle = BattleRecord.capture(_log.version, _setup, _state).to_dict()
		_outcome = _run.record_result(_state)
		if _outcome == Run.Outcome.CONTINUE:
			_show_offer(_run.offer(), "Victory! The Evil Archmage heals to %d/%d. Fight %d is next.%s" % [
				_run.boss_hp, _run.boss_max_hp(boss_def), _run.index + 1, _quip(Barks.VICTORY)])
			_save(true)
		else:
			_log.outcome = "won" if _outcome == Run.Outcome.RUN_WON else "lost in fight %d" % _encounter_number
			# Whoever beat the boss comes back next run, by name; a won run leaves none standing.
			_hints.set_setting("legends", Run.survivors_of(_state, _encounter_number))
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


## Debug builds: every unit view must match the state once playback ends. A mismatch means an
## event the presenter does not show, and is logged as an error so scenarios fail on it.
func _check_views() -> void:
	if not OS.is_debug_build():
		return
	for unit: UnitState in _state.units:
		var problem: String = _presenter.mismatch(unit)
		if problem != "":
			push_error("view out of sync: " + problem)


## Once-only hints for what the boss faces as its turn starts, one at a time.
func _turn_start_hints() -> void:
	if _any_windup():
		_note_hint(&"windup")
	if _state.unit(BOSS_ID).statuses.has(Status.TAUNTED):
		_note_hint(&"taunted")
	if Feel.heroes_adjacent(_state):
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
## every tile of burning ground. Each has its own pattern, so they differ without colour too.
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
	_board_view.show_tiles(LAYER_WINDUP, marked, WINDUP_COLOR, BoardView.Pattern.STRIPES)
	_board_view.show_tiles(LAYER_GROUND, burning, GROUND_COLOR, BoardView.Pattern.DOTS)


func _any_windup() -> bool:
	for unit: UnitState in _state.units:
		if unit.is_alive() and unit.has_windup():
			return true
	return false


func _clear_highlights() -> void:
	for layer: StringName in [LAYER_REACH, LAYER_PATH, LAYER_TARGETS, LAYER_AREA, LAYER_THREAT]:
		_board_view.clear_tiles(layer)
	if not _hit_preview.is_empty():
		_hit_preview = {}
		_presenter.preview_hits({})


func _update_status() -> void:
	var boss: UnitState = _state.unit(BOSS_ID)
	var model := BattleHud.Model.new()
	model.header = "Fight %d/%d   Round %d" % [_encounter_number, _run.encounter_count(), _state.round_number]
	model.ap_current = boss.ap.current
	model.ap_maximum = boss.ap.maximum
	model.ap_per_turn = boss.ap.per_turn
	model.free_steps = boss.ap.move_pool
	model.preview_cost = _previewed_cost(boss)
	model.hint = _hint(boss)
	model.acting = _shown_acting if _presenter.playing else -1
	if _once_hint != "" and _tooltip == "" and _inspected < 0:
		model.hint += "\n" + _once_hint
	model.speed = _presenter.speed
	var locked: bool = _input_state == InputState.LOCKED
	if _input_state == InputState.IDLE and not _undo.is_empty():
		model.cancel_text = "Undo move"
		model.cancel_enabled = true
	else:
		model.cancel_enabled = not locked and _input_state != InputState.IDLE
	model.end_enabled = (_over or not locked) and _offer.is_empty()
	model.end_text = _end_turn_text()
	if _confirm_end:
		model.end_text = "Lose %d AP?" % boss.ap.wasted_if_ended()
	model.armed = _ability.id if _ability != null else &""
	model.locked = locked
	model.cooldowns = boss.cooldowns
	_hud.refresh(_state, BOSS_ID, model)
	if _state.winner() == Team.NONE:
		_grade.set_tension(Feel.tension(_state.round_number))


## The AP the current preview would spend, for the amber pips.
func _previewed_cost(boss: UnitState) -> int:
	match _input_state:
		InputState.MOVE_PREVIEW:
			return boss.move_cost(_preview_path.size())
		InputState.TARGETING, InputState.CAST_PREVIEW:
			return _ability.ap_cost if _ability != null else 0
	return 0


## The hint panel: what the player can do or is about to do.
func _hint(boss: UnitState) -> String:
	if not _offer.is_empty():
		return "Victory! Choose an upgrade." if _over else "Choose an upgrade, then fight %d begins." % _encounter_number
	match _winner_name():
		"boss":
			if _outcome == Run.Outcome.RUN_WON:
				return "Run won! All %d fights cleared." % _run.encounter_count()
			return "Victory! The Evil Archmage heals to %d/%d." % [_run.boss_hp, _run.boss_max_hp(boss_def)]
		"heroes":
			return "Defeat in fight %d. The run is over." % _encounter_number
	if _hero_turns_playing:
		return "Heroes are acting. Tap the board to skip."
	if _tooltip != "":
		return _tooltip
	if _inspected >= 0:
		return BattleText.info_card(_state.unit(_inspected))
	if _confirm_end:
		return "You would lose %d AP (only 2 carry over). Tap again to end the turn." \
			% boss.ap.wasted_if_ended()
	match _input_state:
		InputState.MOVE_PREVIEW:
			var cost: int = boss.move_cost(_preview_path.size())
			return "Move %d steps for %d AP. Tap again to go." % [_preview_path.size(), cost]
		InputState.TARGETING:
			return "%s: pick a target." % _ability.display_name
		InputState.CAST_PREVIEW:
			return "%s: %s Tap again to cast." % [
				_ability.display_name, BattleText.cast_summary(_state, BOSS_ID, _ability, _cast_target)]
	if _any_windup():
		return "Striped red tiles are hit on that hero's next turn. Step off, or push or stun the hero."
	if not _undo.is_empty():
		return "Tap a violet tile to move, pick a spell, or Undo the move."
	return "Tap a violet tile to move, or pick a spell."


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


## The boss's word on how the fight went, on a line of its own and named as its, or "".
func _quip(kind: StringName) -> String:
	var line: String = _presenter.barks.line(kind)
	return "\n%s: \u201c%s\u201d" % [_state.unit(BOSS_ID).def.display_name, line] if line != "" else ""


func _spawn_view(unit: UnitState) -> void:
	var view := UnitView.new()
	view.setup(unit.id, unit.def.color, unit.def.max_hp, unit.def.trait_name != "", ui_icons.statuses, unit.def.id)
	view.body.floating = unit.team == Team.BOSS
	_board_view.add_child(view)
	view.position = _board_view.cell_to_world(unit.pos)
	_presenter.register(view)


func _occupied(cell: Vector2i) -> bool:
	return _state.unit_at(cell) != null


func _frame_camera() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = viewport_size.x / maxf(viewport_size.y, 1.0)
	var insets: Array[float] = _hud.insets()
	_camera.frame(_board_view.centre(), _board_view.board_size(), BoardView.WALL_HEIGHT, aspect,
		insets[0], insets[1], insets[2])
