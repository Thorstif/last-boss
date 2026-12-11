extends Node
## The game's entry: the title screen, then the battle. Continues a saved run when there is one.
## The battle owns the whole run from there (fights, picks, the summary and new runs).

const TITLE_SCENE: PackedScene = preload("res://scenes/title/title.tscn")
const BATTLE_SCENE: PackedScene = preload("res://scenes/battle/battle.tscn")

@export var save_path: String = "user://run.json"
@export var settings_path: String = "user://settings.json"

var _title: Title
var _battle: Battle
var _fade: ScreenFade


func _ready() -> void:
	ButtonFx.watch(self)
	_fade = ScreenFade.new()
	add_child(_fade)
	_title = TITLE_SCENE.instantiate() as Title
	add_child(_title)
	_title.setup(_saved_fight())
	_title.use_settings(settings_path)
	_title.new_run_pressed.connect(_start.bind(false))
	_title.continue_pressed.connect(_start.bind(true))


## What scenario traces record: whichever screen is showing.
func debug_state() -> Dictionary:
	var state: Dictionary = _battle.debug_state() if _battle != null else _title.debug_state()
	state["animating"] = bool(state.get("animating", false)) or _fade.fading()
	return state


## Test hook: use another save file, so scenarios never touch a player's run.
func debug_set_save_path(path: String) -> void:
	save_path = path
	if _title != null:
		_title.setup(_saved_fight())


## Test hook: keep settings (shake, vibration, hints) in another file, so scenarios never touch
## a player's.
func debug_set_settings_path(path: String) -> void:
	settings_path = path
	if _title != null:
		_title.use_settings(path)


## Test hook: forward a call to the battle once it is running.
func debug_battle(method: StringName, args: Array = []) -> Variant:
	return _battle.callv(method, args) if _battle != null else null


func _start(resume: bool) -> void:
	var battle := BATTLE_SCENE.instantiate() as Battle
	battle.autosave = true
	battle.show_notices = true
	battle.save_path = save_path
	battle.hints_path = settings_path
	var saved: Dictionary = RunSave.read(save_path) if resume else {}
	var run: Run = null
	if not saved.is_empty():
		run = Run.from_dict(saved["run"], battle.run_def, battle.boss_def)
	if run != null:
		battle.resume_run = run
		var log_data: Variant = saved.get("log", {})
		battle.resume_log = RunLog.from_dict(log_data if log_data is Dictionary else {})
		battle.resume_offer = bool(saved.get("offer_pending", false))
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		battle.rng_seed = rng.randi_range(1, 2_000_000_000)
	_title.queue_free()
	_title = null
	_battle = battle
	add_child(battle)
	_fade.reveal()


## The fight a saved run would continue from (1-based), or 0 when there is no save.
func _saved_fight() -> int:
	var saved: Dictionary = RunSave.read(save_path)
	if saved.is_empty():
		return 0
	return int((saved["run"] as Dictionary).get("index", 0)) + 1
