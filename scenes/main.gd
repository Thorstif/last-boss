class_name Main
extends Node
## The game's entry: the title screen, then the battle. Continues a saved run when there is one.
## The battle owns the whole run from there (fights, picks, the summary and new runs).
##
## The title comes up first; the battle loads after it, in the background, and is built behind
## it and drawn for a few frames (so its shaders are ready), then hidden. A tap on the title
## only starts the run and reveals it. A tap before it is built builds it there and then.
## This script never names the Battle class: naming it would load the battle's scripts and every
## model they preload before the title could show. It sets and calls the battle by name instead.

const TITLE_SCENE: PackedScene = preload("res://scenes/title/title.tscn")
## Loaded once the title is up, so the title never waits for the battle's models.
const BATTLE_PATH: String = "res://scenes/battle/battle.tscn"
const SOUND_BOARD_SCENE: PackedScene = preload("res://scenes/sound_board/sound_board.tscn")
## Frames the battle is drawn behind the title before it is hidden.
const WARM_FRAMES: int = 3

@export var save_path: String = "user://run.json"
@export var settings_path: String = "user://settings.json"

var _title: Title
## The sound board, while it is open over the title.
var _board: SoundBoard
var _battle: Node3D
var _fade: ScreenFade
## The battle built behind the title, waiting for the tap.
var _next: Node3D
var _load_requested: bool = false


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
	_title.sound_board_requested.connect(_open_sound_board)
	_build_behind_title.call_deferred()


## True once the battle is built behind the title (or already started), for tests.
func battle_ready() -> bool:
	return _next != null or _battle != null


## What scenario traces record: whichever screen is showing.
func debug_state() -> Dictionary:
	var state: Dictionary = _battle.call(&"debug_state") if _battle != null \
		else _board.debug_state() if _board != null else _title.debug_state()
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


func _build_behind_title() -> void:
	await get_tree().process_frame  # the title is on screen first
	if battle_ready():
		return
	_load_requested = ResourceLoader.load_threaded_request(BATTLE_PATH) == OK
	while _load_requested and ResourceLoader.load_threaded_get_status(BATTLE_PATH) \
			== ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		if battle_ready():
			return  # tapped meanwhile: `_start` built it
	_build()
	for frame: int in WARM_FRAMES:
		await get_tree().process_frame
	if _next != null:
		_next.visible = false  # drawn: no need to keep rendering it under the title


## Builds the battle (loading it first if it is not loaded yet), hidden from the title's taps.
func _build() -> void:
	if battle_ready():
		return
	var scene: PackedScene = null
	if _load_requested:
		scene = ResourceLoader.load_threaded_get(BATTLE_PATH) as PackedScene
	if scene == null:
		scene = load(BATTLE_PATH) as PackedScene
	_next = scene.instantiate() as Node3D
	_next.set(&"start_on_ready", false)
	add_child(_next)


func _start(resume: bool) -> void:
	_build()
	var battle: Node3D = _next
	_next = null
	battle.visible = true
	battle.set(&"autosave", true)
	battle.set(&"show_notices", true)
	battle.set(&"save_path", save_path)
	battle.set(&"hints_path", settings_path)
	var saved: Dictionary = RunSave.read(save_path) if resume else {}
	var run: Run = null
	if not saved.is_empty():
		run = Run.from_dict(saved["run"], battle.get(&"run_def"), battle.get(&"boss_def"))
	if run != null:
		battle.set(&"resume_run", run)
		var log_data: Variant = saved.get("log", {})
		battle.set(&"resume_log", RunLog.from_dict(log_data if log_data is Dictionary else {}))
		battle.set(&"resume_offer", bool(saved.get("offer_pending", false)))
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		battle.set(&"rng_seed", rng.randi_range(1, 2_000_000_000))
	_title.queue_free()
	_title = null
	_battle = battle
	battle.call(&"start")
	_fade.reveal()


## The sound board, over the title (a tap there has already unlocked the browser's audio).
func _open_sound_board() -> void:
	_board = SOUND_BOARD_SCENE.instantiate() as SoundBoard
	add_child(_board)
	_title.visible = false
	_board.closed.connect(func() -> void:
		_board.queue_free()
		_board = null
		_title.visible = true)


## The fight a saved run would continue from (1-based), or 0 when there is no save.
func _saved_fight() -> int:
	var saved: Dictionary = RunSave.read(save_path)
	if saved.is_empty():
		return 0
	return int((saved["run"] as Dictionary).get("index", 0)) + 1
