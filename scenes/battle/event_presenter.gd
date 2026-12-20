class_name EventPresenter
extends Node
## Plays what the rules reported, in order, as animation. The rules have long finished by
## the time anything here runs, so this never decides anything. The juice (spell effects,
## hit-stop, shake, dodges, death falls, banners, callouts, the fight's result) follows Feel's
## decisions and SpellFx's looks. It also shows what the board means between playbacks: the
## aiming preview on health bars, Taunt tethers, and heroes filing in at a fight's start. And
## who says what: heroes' last words when they fall alone, the Archmage's rare remarks (Barks).

signal finished
## A turn banner should show ("Your turn", "Heroes' turn").
signal banner_shown(text: String)
## A multi-kill callout ("Double kill!") should be stamped.
signal callout_shown(text: String)
## The fight is decided: "Victory!" or "Defeated", and whether the boss won.
signal outcome_shown(text: String, won: bool)
## Someone says something: `speaker` ("Brannoc the Knight", "The Archmage") and the line.
signal speech_shown(speaker: String, line: String, boss: bool)
## A unit's turn starts on screen (playback runs behind the state, so the turn strip follows this).
signal turn_shown(unit_id: int)

const CAST_SECONDS: float = 0.25
## Magic gathering in the caster's hands while it winds back to cast.
const GATHER_SECONDS: float = 0.22
const HIT_SECONDS: float = 0.18
## Death falls: a normal one, and the fight's last (played slower, the moment held).
const DEATH_SECONDS: float = 0.4
const FINAL_DEATH_SECONDS: float = 1.0
const FINAL_HOLD_SECONDS: float = 0.35
## Kept for traces: the cues of the latest playback, oldest first, at most this many.
const MAX_CUES: int = 40
## Heroes filing in: they queue outside the door, the first this many tiles out and each next one
## a tile further back, and set off this far apart.
const ENTER_STAGGER: float = 0.1
const ENTER_OUTSIDE: int = 2
## A hero filing in steps out of the dark beyond the gateway: hidden until it stands in the
## gateway (anything behind the far wall shows above it on screen), then lightening from black
## over EMERGE_SECONDS.
const EMERGE_SECONDS: float = 0.3
## How long the portcullis takes to fall shut behind the heroes.
const GATE_SECONDS: float = 0.22
const OUTCOME_SECONDS: float = 0.6
const CALLOUT_SECONDS: float = 0.6
## A slam (pushed into a wall, pillar or unit) lingers a little longer than a plain hit.
const SLAM_SECONDS: float = 0.2
const SLAM_COLOR: Color = Color(1.0, 0.78, 0.36)
## "Slam!" lingers and drifts slower than the damage number popped with it, so the two part.
const SLAM_PACE: float = 1.8
const SLAM_NUMBER_DELAY: float = 0.16
## "Slam!" starts this much lower than a damage number: across the hero, under its health bar.
const SLAM_DROP: float = 0.5

var playing: bool = false
## The player's game-feel settings.
var feel: Feel = Feel.new()
## The boss's unit id: hits on it vibrate, and its turn gets the "Your turn" banner.
var boss_id: int = 0
## What the latest playback showed, for traces: "fx:fireball", "dodged", "final_blow", ...
var cues: Array[String] = []
## The Archmage's remarks and heroes' last words. Without lore nobody speaks.
var barks: Barks = Barks.new()
## Unit id -> {"title": "Brannoc the Knight", "name": "Brannoc", "legend": bool} for named heroes.
var heroes: Dictionary[int, Dictionary] = {}
## Playback speed: 1, 2 or 3 times normal. Rules are untouched; only waits and tweens shrink.
var speed: float = 1.0

var _skipping: bool = false

var _board_view: BoardView
var _camera: BoardCamera
var _views: Dictionary[int, UnitView] = {}
## Ability id -> definition, for every unit in the fight: how each spell looks.
var _abilities: Dictionary = {}
## Indices into the playing events of wind-ups that hit nobody.
var _dodges: Array[int] = []
var _banner: String = ""
## Last-death index -> heroes killed, for the playing events' multi-kills.
var _multi: Dictionary = {}
## Taunted unit id -> its tether to the taunter.
var _tethers: Dictionary[int, Tether] = {}
## Heroes waiting to file in, or filing in: unit id -> the walk, door to their tile.
var _entering: Dictionary[int, Array] = {}
## The staged heroes have set off (their walks stay listed so a playback can snap them).
var _walking: bool = false
## The portcullis is up, waiting for the heroes to come in.
var _gate_open: bool = false
## Where the latest death happened, for the victory push-in.
var _last_death: Vector3 = Vector3.ZERO
## Indices into the playing events of heroes who fall alone (they get last words).
var _lone: Array[int] = []
## The music follows what is shown: whose turn ("plan" or "heroes"), and any hero charging a wind-up.
var _music_turn: StringName = &"calm"


func setup(board_view: BoardView, camera: BoardCamera) -> void:
	_board_view = board_view
	_camera = camera


## The abilities of every unit in the fight (upgraded ones included), so casts know their look.
func set_abilities(abilities: Dictionary) -> void:
	_abilities = abilities
	_banner = ""


## Takes on a unit's view, already in place. The boss starts out facing the doors, awaiting
## the heroes.
func register(view: UnitView) -> void:
	_views[view.unit_id] = view
	if view.unit_id == boss_id:
		view.body.face(_board_view.doors() - view.position, 0.0)


## Removes every unit view, for the start of a new encounter.
func clear() -> void:
	for view: UnitView in _views.values():
		view.queue_free()
	_views.clear()
	for tether: Tether in _tethers.values():
		tether.queue_free()
	_tethers.clear()
	_entering.clear()
	_walking = false
	_gate_open = false
	heroes.clear()
	barks.new_fight()


## The aiming preview: `hits` is Feel.hit_preview's answer. Every other bar is cleared.
func preview_hits(hits: Dictionary) -> void:
	for id: int in _views:
		var hit: Dictionary = hits.get(id, {})
		if hit.is_empty():
			_views[id].bar.clear_preview()
		else:
			_views[id].bar.preview(hit["damage"], hit["shield"], hit["lethal"])


## Puts `heroes` outside the door, out of sight in the dark, ready to file in to where they
## stand. `enter` starts them.
func stage_entrance(heroes: Array[UnitState], board: BoardDef) -> void:
	_entering.clear()
	_walking = false
	for index: int in heroes.size():
		var hero: UnitState = heroes[index]
		var walk: Array[Vector2i] = Feel.entrance_walk(board, hero.pos, ENTER_OUTSIDE + index)
		var points: Array[Vector3] = []
		for tile: Vector2i in walk:
			points.append(_board_view.cell_to_world(tile))
		_entering[hero.id] = points
		_views[hero.id].teleport_to(points[0])
		_views[hero.id].visible = false
	_gate_open = true
	_board_view.set_gate(false)


## The staged heroes walk in, one after another. Any playback or sync snaps them into place.
func enter() -> void:
	if _walking:
		return
	_walking = true
	var order: int = 0
	var longest: float = 0.0
	for id: int in _entering:
		var points: Array[Vector3] = []
		points.assign(_entering[id])
		_views[id].move_along(points.slice(1), 1.0, order * ENTER_STAGGER)
		# Points before the gateway: ENTER_OUTSIDE + order of them (Feel.entrance_walk).
		var steps_in_dark: int = ENTER_OUTSIDE + order
		get_tree().create_timer(order * ENTER_STAGGER + steps_in_dark * UnitView.STEP_SECONDS) \
			.timeout.connect(_emerge.bind(id))
		longest = maxf(longest, order * ENTER_STAGGER + (points.size() - 1) * UnitView.STEP_SECONDS)
		order += 1
	if not _entering.is_empty():
		_cue("entrance")
		GameSounds.play(&"gate_open")
	# The last one in, the portcullis slams shut behind them.
	get_tree().create_timer(longest + 0.1).timeout.connect(_shut_gate)


## Heroes still waiting outside the door, for traces.
func waiting_to_enter() -> int:
	return 0 if _walking else _entering.size()


## Each tether as [taunted, taunter], for traces.
func tethers() -> Array:
	var ends: Array = []
	for tether: Tether in _tethers.values():
		ends.append(tether.ends())
	return ends


func play(events: Array[BattleEvent]) -> void:
	playing = true
	_skipping = false
	cues.clear()
	_finish_entrance()
	_dodges = Feel.dodged(events, _abilities)
	_multi = Feel.multi_kills(events, boss_id)
	_lone = Feel.lone_deaths(events, boss_id)
	for index: int in events.size():
		await _play_one(events, index)
	playing = false
	_skipping = false
	finished.emit()


## Jumps to the end of what is playing: every remaining event is shown at once.
func skip() -> void:
	if playing:
		_skipping = true


func _play_one(events: Array[BattleEvent], index: int) -> void:
	var event: BattleEvent = events[index]
	var view: UnitView = _views.get(event.unit_id)
	match event.kind:
		BattleEvent.Kind.UNIT_MOVED:
			if _skipping:
				view.teleport_to(_board_view.cell_to_world(event.tiles[-1]))
				return
			var points: Array[Vector3] = []
			for tile: Vector2i in event.tiles:
				points.append(_board_view.cell_to_world(tile))
			await view.move_along(points, speed)
		BattleEvent.Kind.ABILITY_CAST:
			await _cast(event, view)
		BattleEvent.Kind.WINDUP_DECLARED:
			view.body.set_charging(true)
			_refresh_music()
			if not _skipping:
				await view.body.anticipate(speed)
				_cue("windup:%s" % event.ref)
				GameSounds.play(&"windup")
				await _pause(CAST_SECONDS)
		BattleEvent.Kind.WINDUP_RESOLVED:
			view.body.set_charging(false)
			_refresh_music()
			await _cast(event, view)
			if _dodges.has(index) and _views.has(boss_id) and not _skipping:
				_views[boss_id].dodge(speed)
				_cue("dodged")
				GameSounds.play(&"dodge")
				_bark(Barks.DODGE)
				await _pause(0.35)
		BattleEvent.Kind.WINDUP_CANCELLED:
			view.body.set_charging(false)
			_refresh_music()
			if not _skipping:
				view.pop_text("Interrupted!", UnitView.DODGE_COLOR, 34)
				_cue("interrupted")
				GameSounds.play(&"interrupted")
		BattleEvent.Kind.DAMAGE:
			view.set_hp(event.result)
			if not _skipping:
				_hit(view, event)
				if event.unit_id == boss_id and event.result > 0:
					if view.bar.low():
						_bark(Barks.LOW)
					elif event.amount >= Feel.BIG_HIT:
						_bark(Barks.HURT)
				await _pause(HIT_SECONDS + _hitstop(event.amount) + (SLAM_SECONDS if _slam(event) else 0.0))
		BattleEvent.Kind.HEAL:
			view.set_hp(event.result)
			if not _skipping:
				view.pop_number(event.amount, true)
				GameSounds.play(&"heal")
				SpellFx.burst(_board_view, view.chest(), SpellFx.HEAL, 14, 1.4)
			await _pause(HIT_SECONDS)
		BattleEvent.Kind.UNIT_DIED:
			_untether(event.unit_id)
			view.body.set_charging(false)
			_refresh_music()
			await _die(view, Feel.is_final_blow(events, index))
			if _multi.has(index) and not _skipping:
				_callout(Feel.callout_for(_multi[index]))
				_bark(Barks.MULTI_KILL)
				await _pause(CALLOUT_SECONDS)  # its moment, before a result can stamp over it
			elif not _skipping:
				_famous_last(event.unit_id, _lone.has(index))
		BattleEvent.Kind.UNIT_TELEPORTED:
			await _blink(view, event)
		BattleEvent.Kind.UNIT_PUSHED:
			var landing: Vector3 = _board_view.cell_to_world(event.tiles[1])
			if _skipping:
				view.teleport_to(landing)
				return
			GameSounds.play(&"push")
			await view.slide_to(landing, event.amount, speed)
			SpellFx.dust(_board_view, landing)
		BattleEvent.Kind.SHIELD_CHANGED:
			view.set_shield(event.result)
			if not _skipping and event.amount != 0:
				GameSounds.play(&"shield_up" if event.amount > 0 else &"shield_break" if event.result == 0 else &"")
		BattleEvent.Kind.STATUS_APPLIED:
			view.add_status(event.ref)
			if not _skipping:
				GameSounds.play(GameSounds.status_sound(event.ref))
			if event.ref == Status.TAUNTED:
				_tether(event.unit_id, event.source_id)
		BattleEvent.Kind.STATUS_REMOVED:
			view.remove_status(event.ref)
			if event.ref == Status.TAUNTED:
				_untether(event.unit_id)
		BattleEvent.Kind.TURN_STARTED:
			turn_shown.emit(event.unit_id)
			await _turn_banner(event)
		BattleEvent.Kind.STATUS_RESISTED:
			if not _skipping:
				GameSounds.play(&"resist")
		BattleEvent.Kind.GROUND_ADDED:
			if not _skipping:
				GameSounds.play(&"ignite")
		BattleEvent.Kind.BATTLE_ENDED:
			await _outcome(event.result == Team.BOSS)
		_:
			pass


## A cast, or a wind-up going off: the caster winds up, then the spell's effect plays out up to
## the moment it lands (the damage events that follow show the hit).
func _cast(event: BattleEvent, caster: UnitView) -> void:
	var ability: AbilityDef = _abilities.get(event.ref)
	if _skipping or caster == null or ability == null:
		await _pause(CAST_SECONDS)
		return
	_cue("fx:%s" % event.ref)
	GameSounds.play(GameSounds.cast_sound(SpellFx.style_for(ability)))
	var from: Vector3 = caster.chest()
	var to: Vector3 = _aim_point(event.tiles, ability, from)
	caster.body.face(to - from)
	var color: Color = SpellFx.color_for(ability)
	var style: SpellFx.Style = SpellFx.style_for(ability)
	if style not in [SpellFx.Style.ARROW, SpellFx.Style.LUNGE]:  # magic gathers; steel does not
		SpellFx.gather(_board_view, from, color, GATHER_SECONDS / speed)
	await caster.body.anticipate(speed)
	match style:
		SpellFx.Style.BOLT, SpellFx.Style.ARROW:
			var arrow: bool = SpellFx.style_for(ability) == SpellFx.Style.ARROW
			var seconds: float = clampf(from.distance_to(to) * (0.035 if arrow else 0.05), 0.1, 0.3)
			SpellFx.fly(_board_view, from, to, color, seconds / speed, 0.0, arrow)
			await _pause(seconds)
			SpellFx.burst(_board_view, to, color, 14, 1.8)
			if not arrow:
				SpellFx.floor_light(_board_view, to, color, 0.6, 0.35 / speed)
		SpellFx.Style.FIREBALL:
			var ground: Vector3 = Vector3(to.x, 0.1, to.z)
			SpellFx.fly(_board_view, from, ground, color, 0.32 / speed, 1.3, false, 0.26)
			await _pause(0.32)
			SpellFx.burst(_board_view, ground + Vector3.UP * 0.3, color, 40, 3.2)
			SpellFx.ring(_board_view, ground, color, 0.3, ability.radius + 0.6, 0.35 / speed)
			SpellFx.floor_light(_board_view, ground, color, ability.radius + 0.9, 0.7 / speed)
			SpellFx.linger(_board_view, ground + Vector3.UP * 0.2, SpellFx.EMBER, 16, ability.radius + 0.3, 0.9)
			GameSounds.play(&"boom")
			_shake(0.3)
		SpellFx.Style.NOVA:
			var feet: Vector3 = caster.global_position
			SpellFx.ring(_board_view, feet, color, 0.3, ability.radius + 0.7, 0.3 / speed)
			SpellFx.burst(_board_view, feet + Vector3.UP * 0.3, color, 30, 2.6)
			SpellFx.floor_light(_board_view, feet, color, ability.radius + 0.8, 0.5 / speed)
			SpellFx.linger(_board_view, feet + Vector3.UP * 0.4, color, 14, ability.radius + 0.4, -0.15)
			await _pause(0.16)
		SpellFx.Style.WAVE:
			var lane: Array[Vector3] = []
			for tile: Vector2i in event.tiles:
				lane.append(_board_view.cell_to_world(tile))
			SpellFx.wave(_board_view, lane, color, 0.24 / speed)
			await _pause(0.14)
		SpellFx.Style.BLINK:
			SpellFx.burst(_board_view, from, color, 16, 1.5)
		SpellFx.Style.LUNGE:
			await caster.body.lunge(to, speed)
			SpellFx.burst(_board_view, to, SpellFx.ARROW_COLOR, 10, 1.6)
		SpellFx.Style.MOTE:
			SpellFx.fly(_board_view, from, to, color, 0.3 / speed, 0.5)
			await _pause(0.3)
			SpellFx.flash(_board_view, to, color, 0.9, 0.25 / speed)
		SpellFx.Style.SMITE:
			SpellFx.column(_board_view, Vector3(to.x, 0.0, to.z), color, 0.3 / speed)
			await _pause(0.12)
		SpellFx.Style.PRAYER:
			SpellFx.column(_board_view, caster.global_position, color, 0.45 / speed, true)
			SpellFx.linger(_board_view, caster.global_position + Vector3.UP * 0.3, color, 12, 0.6, 0.8)
			await _pause(0.18)
		SpellFx.Style.TAUNT:
			SpellFx.ring(_board_view, caster.global_position, color, 0.3, 1.4, 0.35 / speed)
			SpellFx.ring(_board_view, Vector3(to.x, 0.0, to.z), color, 0.9, 0.3, 0.3 / speed)
			await _pause(0.15)


## Where a spell is aimed, at chest height: the middle of the tiles it hits, or for a lane (the
## caster's line) the far end. A spell on nobody (Blink) aims at the caster.
func _aim_point(tiles: Array[Vector2i], ability: AbilityDef, from: Vector3) -> Vector3:
	if tiles.is_empty():
		return from
	if ability.shape == AbilityDef.Shape.LINE:
		return _board_view.cell_to_world(tiles[-1]) + Vector3.UP * SpellFx.FLY_HEIGHT
	var sum := Vector3.ZERO
	for tile: Vector2i in tiles:
		sum += _board_view.cell_to_world(tile)
	return sum / tiles.size() + Vector3.UP * SpellFx.FLY_HEIGHT


## A hit lands: flash and squash with hit-stop, the number, a shake, and a buzz if it was the boss.
func _hit(view: UnitView, event: BattleEvent) -> void:
	if _slam(event):
		# Thrown into a wall, pillar or unit: it jolts into it, dust bursts off the contact.
		var obstacle: Vector3 = _board_view.cell_to_world(event.tiles[1])
		view.body.impact(_hitstop(event.amount), speed, obstacle - view.global_position)
		SpellFx.dust(_board_view, view.global_position.lerp(obstacle, 0.5), 0.5)
		view.pop_text("Slam!", SLAM_COLOR, 48, SLAM_PACE, SLAM_DROP)
		GameSounds.play(&"slam")
		_shake(0.15)
		_cue("slam")
		# The number follows a beat later, above it, and outpaces it.
		get_tree().create_timer(SLAM_NUMBER_DELAY / speed).timeout.connect(view.pop_number.bind(event.amount))
	else:
		view.body.impact(_hitstop(event.amount), speed)
		view.pop_number(event.amount, false, event.source_id < 0)
	_shake(Feel.shake_for(event.amount))
	var big: bool = event.amount >= Feel.BIG_HIT
	GameSounds.play(&"boss_hurt" if event.unit_id == boss_id else &"hurt", 4.0 if big else 0.0)
	if event.unit_id == boss_id:
		_vibrate(40 if event.amount >= Feel.BIG_HIT else 20)
	_cue("hit:%d" % event.amount)


func _slam(event: BattleEvent) -> bool:
	return event.ref == Effects.SLAM and event.tiles.size() == 2


func _hitstop(amount: int) -> float:
	return Feel.hitstop_for(amount) if feel.shake and not _skipping else 0.0


func _die(view: UnitView, final: bool) -> void:
	_last_death = view.global_position
	if _skipping:
		view.die()
		return
	var feet: Vector3 = view.global_position
	if view.unit_id == boss_id:
		# The Archmage crumbles: shards of its magic scatter as it falls.
		SpellFx.burst(_board_view, view.chest(), SpellFx.ARCANE, 40, 2.8)
		SpellFx.ring(_board_view, feet, SpellFx.ARCANE, 0.3, 1.6, 0.5)
	# Dust where the body hits the floor (it falls off its tile's centre), as it hits.
	view.body.fell.connect(func(where: Vector3) -> void: SpellFx.dust(_board_view, where), CONNECT_ONE_SHOT)
	GameSounds.play(&"boss_death" if view.unit_id == boss_id else &"final_blow" if final else &"death")
	if final:
		_cue("final_blow")
		_shake(0.6)
		_vibrate(80)
		await view.die(FINAL_DEATH_SECONDS / speed)
		await _pause(FINAL_HOLD_SECONDS)
		return
	_cue("death")
	_vibrate(30)
	await view.die(DEATH_SECONDS / speed)


## The fight is decided. Victory: the view pushes in on the last fall and sparkles ring the boss.
## Defeat: the world drains of colour (Battle's job, on the signal).
func _outcome(won: bool) -> void:
	_cue("victory" if won else "defeat")
	_music_turn = &"calm"
	_refresh_music()
	if not _skipping:
		GameSounds.play(&"victory" if won else &"defeat")
	outcome_shown.emit("Victory!" if won else "Defeated", won)
	if _skipping:
		return
	if won:
		if _camera != null:
			_camera.push_in(_last_death)
		var boss: UnitView = _views.get(boss_id)
		if boss != null:
			SpellFx.ring(_board_view, boss.global_position, SpellFx.GOLD, 0.3, 1.4, 0.5)
			SpellFx.burst(_board_view, boss.chest(), SpellFx.GOLD, 30, 2.0)
		feel.buzz(50)
	await _pause(OUTCOME_SECONDS)


## The Archmage remarks on `kind`, if it has a line left for it this fight.
func _bark(kind: StringName) -> void:
	var line: String = barks.line(kind)
	if line != "":
		speech_shown.emit("The Evil Archmage", line, true)
		_cue("bark:%s" % kind)


## A named hero has fallen: a legend gets the Archmage's remark, one who fell alone says
## their last words.
func _famous_last(unit_id: int, alone: bool) -> void:
	var hero: Dictionary = heroes.get(unit_id, {})
	if hero.is_empty():
		return
	if hero.get("legend", false):
		_bark(Barks.LEGEND)
		return
	if not alone:
		return
	var words: String = barks.last_words(str(hero["name"]))
	if words != "":
		speech_shown.emit(str(hero["title"]), words, false)
		_cue("last_words")


func _callout(text: String) -> void:
	if text == "":
		return
	callout_shown.emit(text)
	GameSounds.play(&"callout")
	_cue("callout:%s" % text)
	_shake(0.35)
	_vibrate(60)


func _tether(taunted: int, taunter: int) -> void:
	_untether(taunted)
	if not _views.has(taunted) or not _views.has(taunter):
		return
	var tether := Tether.new()
	_board_view.add_child(tether)
	tether.setup(_views[taunted], _views[taunter])
	_tethers[taunted] = tether


## Drops the tether from `unit_id`, and any tether to it.
func _untether(unit_id: int) -> void:
	for taunted: int in _tethers.keys():
		if taunted == unit_id or _tethers[taunted].ends().has(unit_id) or _tethers[taunted].ends().is_empty():
			_tethers[taunted].queue_free()
			_tethers.erase(taunted)


## A hero filing in steps out of the dark: it shows, black, and lightens to its own colours.
func _emerge(unit_id: int) -> void:
	if not _walking or not _entering.has(unit_id):
		return  # already in place (skipped or synced)
	var view: UnitView = _views[unit_id]
	view.visible = true
	view.body.set_tint(Color.BLACK, 1.0)
	view.create_tween().tween_method(func(amount: float) -> void: view.body.set_tint(Color.BLACK, amount),
		1.0, 0.0, EMERGE_SECONDS)


## A hero that was waiting in the dark, shown in its own colours.
func _reveal(unit_id: int) -> void:
	_views[unit_id].visible = true
	_views[unit_id].body.set_tint(Color.WHITE, 0.0)


## Heroes still filing in jump to where they stand.
func _finish_entrance() -> void:
	for id: int in _entering:
		var points: Array = _entering[id]
		_reveal(id)
		_views[id].teleport_to(points[-1])
	_entering.clear()
	_walking = false
	_shut_gate()


## The heroes are in: the portcullis drops behind them with a jolt and a puff of dust.
func _shut_gate() -> void:
	if not _gate_open:
		return
	_gate_open = false
	_cue("portcullis")
	if _skipping:
		_board_view.set_gate(true)
		return
	await _board_view.set_gate(true, GATE_SECONDS)
	GameSounds.play(&"gate_shut")
	_shake(0.3)
	_vibrate(30)
	SpellFx.dust(_board_view, _board_view.gate_foot(), _board_view.gate_width())


func _blink(view: UnitView, event: BattleEvent) -> void:
	var landing: Vector3 = _board_view.cell_to_world(event.tiles[1])
	if _skipping:
		view.teleport_to(landing)
		return
	SpellFx.burst(_board_view, view.chest(), SpellFx.ARCANE, 18, 1.6)
	GameSounds.play(&"vanish")
	await view.body.vanish(speed)
	view.teleport_to(landing)
	SpellFx.burst(_board_view, view.chest(), SpellFx.ARCANE, 18, 1.6)
	GameSounds.play(&"appear")
	await view.body.appear(speed)


func _turn_banner(event: BattleEvent) -> void:
	_music_turn = &"plan" if event.unit_id == boss_id else &"heroes"
	_refresh_music()
	var text: String = Feel.banner_for(event, boss_id, _banner)
	if text == "":
		return
	_banner = text
	if _skipping or speed > 1.0:
		return
	banner_shown.emit(text)
	GameSounds.play(&"your_turn" if event.unit_id == boss_id else &"heroes_turn")
	_cue("banner:%s" % text)
	if event.unit_id != boss_id:
		await _pause(0.35)


func _shake(strength: float) -> void:
	if _camera != null and not _skipping:
		_camera.shake(strength)


func _vibrate(milliseconds: int) -> void:
	if not _skipping:
		feel.buzz(milliseconds)


func _cue(text: String) -> void:
	cues.append(text)
	if cues.size() > MAX_CUES:
		cues.pop_front()


## Waits `seconds` at the current speed, or not at all while skipping.
func _pause(seconds: float) -> void:
	if _skipping:
		return
	await get_tree().create_timer(seconds / speed).timeout


## Makes `unit_id` glow as the selected unit (-1: none), and no other.
func highlight(unit_id: int) -> void:
	for id: int in _views:
		_views[id].body.selected = id == unit_id


## The units glowing as selected, for traces.
func highlighted() -> Array:
	return _views.keys().filter(func(id: int) -> bool: return _views[id].body.selected)


## The health and status text over a unit, for scenarios.
func label_of(unit_id: int) -> String:
	return _views[unit_id].label_text()


## What a unit's health bar previews ("-7 KO"), for traces.
func preview_text(unit_id: int) -> String:
	return _views[unit_id].bar.preview_text()


## The status looks drawn on a unit, for traces.
func effects_of(unit_id: int) -> Array[String]:
	return _views[unit_id].shown_effects()


## Test-hook helpers: change a view without playing an event.
func teleport(unit_id: int, point: Vector3) -> void:
	_views[unit_id].teleport_to(point)


func set_hp(unit_id: int, hp: int) -> void:
	_views[unit_id].set_hp(hp)


## Puts a unit's view exactly where the state says, with no animation (undo, staging).
func sync(unit: UnitState) -> void:
	if _entering.has(unit.id):
		_reveal(unit.id)
	_entering.erase(unit.id)
	var view: UnitView = _views[unit.id]
	view.teleport_to(_board_view.cell_to_world(unit.pos))
	view.set_hp(unit.hp)
	view.set_shield(unit.shield)
	view.set_statuses(unit.statuses.keys())
	view.body.rest()
	view.body.set_charging(unit.is_alive() and unit.has_windup())
	view.visible = unit.is_alive()
	_refresh_music()
	if unit.is_alive() and unit.statuses.has(Status.TAUNTED) and unit.taunter >= 0:
		_tether(unit.id, unit.taunter)
	elif _tethers.has(unit.id):
		_untether(unit.id)


## How a unit's view differs from the state, or "" when it matches. Debug builds check this
## after every playback, so an event the presenter forgot to show is caught at once.
func mismatch(unit: UnitState) -> String:
	var view: UnitView = _views.get(unit.id)
	if view == null:
		return "unit %d has no view" % unit.id
	if view.visible != unit.is_alive():
		return "unit %d: view %s but the unit is %s" % [
			unit.id, "shown" if view.visible else "hidden", "alive" if unit.is_alive() else "dead"]
	if not unit.is_alive():
		return ""
	var cell: Vector2i = _board_view.world_to_cell(view.position)
	if cell != unit.pos:
		return "unit %d: view on %s, state on %s" % [unit.id, cell, unit.pos]
	if view.shown_hp() != unit.hp:
		return "unit %d: view shows %d health, state has %d" % [unit.id, view.shown_hp(), unit.hp]
	if view.body.charging() != unit.has_windup():
		return "unit %d: view %s a wind-up, state %s" % [
			unit.id, "charges" if view.body.charging() else "shows no", "has one" if unit.has_windup() else "has none"]
	return ""


## Sets the music's mood: whose turn is showing, and danger while any hero shows a wind-up charging.
func _refresh_music() -> void:
	var danger: bool = false
	for view: UnitView in _views.values():
		danger = danger or (view.visible and view.body.charging())
	GameSounds.set_mood(_music_turn, danger)
