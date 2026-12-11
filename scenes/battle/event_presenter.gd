class_name EventPresenter
extends Node
## Plays what the rules reported, in order, as animation. The rules have long finished by
## the time anything here runs, so this never decides anything. The juice (spell effects,
## hit-stop, shake, dodges, death falls, banners) follows Feel's decisions and SpellFx's looks.

signal finished
## A turn banner should show ("Your turn", "Heroes' turn").
signal banner_shown(text: String)

const CAST_SECONDS: float = 0.25
const HIT_SECONDS: float = 0.18
## Death falls: a normal one, and the fight's last (played slower, the moment held).
const DEATH_SECONDS: float = 0.4
const FINAL_DEATH_SECONDS: float = 1.0
const FINAL_HOLD_SECONDS: float = 0.35
## Kept for traces: the cues of the latest playback, oldest first, at most this many.
const MAX_CUES: int = 40

var playing: bool = false
## The player's game-feel settings.
var feel: Feel = Feel.new()
## The boss's unit id: hits on it vibrate, and its turn gets the "Your turn" banner.
var boss_id: int = 0
## What the latest playback showed, for traces: "fx:fireball", "dodged", "final_blow", ...
var cues: Array[String] = []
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


func setup(board_view: BoardView, camera: BoardCamera) -> void:
	_board_view = board_view
	_camera = camera


## The abilities of every unit in the fight (upgraded ones included), so casts know their look.
func set_abilities(abilities: Dictionary) -> void:
	_abilities = abilities
	_banner = ""


func register(view: UnitView) -> void:
	_views[view.unit_id] = view


## Removes every unit view, for the start of a new encounter.
func clear() -> void:
	for view: UnitView in _views.values():
		view.queue_free()
	_views.clear()


func play(events: Array[BattleEvent]) -> void:
	playing = true
	_skipping = false
	cues.clear()
	_dodges = Feel.dodged(events, _abilities)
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
			if not _skipping:
				await view.body.anticipate(speed)
				_cue("windup:%s" % event.ref)
				await _pause(CAST_SECONDS)
		BattleEvent.Kind.WINDUP_RESOLVED:
			view.body.set_charging(false)
			await _cast(event, view)
			if _dodges.has(index) and _views.has(boss_id) and not _skipping:
				_views[boss_id].dodge(speed)
				_cue("dodged")
				await _pause(0.35)
		BattleEvent.Kind.WINDUP_CANCELLED:
			view.body.set_charging(false)
			if not _skipping:
				view.pop_text("Interrupted!", UnitView.DODGE_COLOR, 34)
				_cue("interrupted")
		BattleEvent.Kind.DAMAGE:
			view.set_hp(event.result)
			if not _skipping:
				_hit(view, event)
				await _pause(HIT_SECONDS + _hitstop(event.amount))
		BattleEvent.Kind.HEAL:
			view.set_hp(event.result)
			if not _skipping:
				view.pop_number(event.amount, true)
				SpellFx.burst(_board_view, view.chest(), SpellFx.HEAL, 14, 1.4)
			await _pause(HIT_SECONDS)
		BattleEvent.Kind.UNIT_DIED:
			await _die(view, Feel.is_final_blow(events, index))
		BattleEvent.Kind.UNIT_TELEPORTED:
			await _blink(view, event)
		BattleEvent.Kind.UNIT_PUSHED:
			var landing: Vector3 = _board_view.cell_to_world(event.tiles[1])
			if _skipping:
				view.teleport_to(landing)
				return
			await view.slide_to(landing, event.amount, speed)
			SpellFx.dust(_board_view, landing)
		BattleEvent.Kind.SHIELD_CHANGED:
			view.set_shield(event.result)
		BattleEvent.Kind.STATUS_APPLIED:
			view.add_status(event.ref)
		BattleEvent.Kind.STATUS_REMOVED:
			view.remove_status(event.ref)
		BattleEvent.Kind.TURN_STARTED:
			await _turn_banner(event)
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
	await caster.body.anticipate(speed)
	var color: Color = SpellFx.color_for(ability)
	var from: Vector3 = caster.chest()
	var to: Vector3 = _aim_point(event.tiles, ability, from)
	match SpellFx.style_for(ability):
		SpellFx.Style.BOLT, SpellFx.Style.ARROW:
			var arrow: bool = SpellFx.style_for(ability) == SpellFx.Style.ARROW
			var seconds: float = clampf(from.distance_to(to) * (0.035 if arrow else 0.05), 0.1, 0.3)
			SpellFx.fly(_board_view, from, to, color, seconds / speed, 0.0, arrow)
			await _pause(seconds)
			SpellFx.burst(_board_view, to, color, 14, 1.8)
		SpellFx.Style.FIREBALL:
			var ground: Vector3 = Vector3(to.x, 0.1, to.z)
			SpellFx.fly(_board_view, from, ground, color, 0.32 / speed, 1.3, false, 0.26)
			await _pause(0.32)
			SpellFx.burst(_board_view, ground + Vector3.UP * 0.3, color, 40, 3.2)
			SpellFx.ring(_board_view, ground, color, 0.3, ability.radius + 0.6, 0.35 / speed)
			_shake(0.3)
		SpellFx.Style.NOVA:
			var feet: Vector3 = caster.global_position
			SpellFx.ring(_board_view, feet, color, 0.3, ability.radius + 0.7, 0.3 / speed)
			SpellFx.burst(_board_view, feet + Vector3.UP * 0.3, color, 30, 2.6)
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
		SpellFx.Style.SMITE:
			SpellFx.column(_board_view, Vector3(to.x, 0.0, to.z), color, 0.3 / speed)
			await _pause(0.12)
		SpellFx.Style.PRAYER:
			SpellFx.column(_board_view, caster.global_position, color, 0.45 / speed, true)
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
	view.body.impact(_hitstop(event.amount), speed)
	view.pop_number(event.amount, false, event.source_id < 0)
	_shake(Feel.shake_for(event.amount))
	if event.unit_id == boss_id:
		_vibrate(40 if event.amount >= Feel.BIG_HIT else 20)
	_cue("hit:%d" % event.amount)


func _hitstop(amount: int) -> float:
	return Feel.hitstop_for(amount) if feel.shake and not _skipping else 0.0


func _die(view: UnitView, final: bool) -> void:
	if _skipping:
		view.die()
		return
	var feet: Vector3 = view.global_position
	if final:
		_cue("final_blow")
		_shake(0.6)
		_vibrate(80)
		await view.die(FINAL_DEATH_SECONDS / speed)
		SpellFx.dust(_board_view, feet)
		await _pause(FINAL_HOLD_SECONDS)
		return
	_cue("death")
	_vibrate(30)
	await view.die(DEATH_SECONDS / speed)
	SpellFx.dust(_board_view, feet)


func _blink(view: UnitView, event: BattleEvent) -> void:
	var landing: Vector3 = _board_view.cell_to_world(event.tiles[1])
	if _skipping:
		view.teleport_to(landing)
		return
	SpellFx.burst(_board_view, view.chest(), SpellFx.ARCANE, 18, 1.6)
	await view.body.vanish(speed)
	view.teleport_to(landing)
	SpellFx.burst(_board_view, view.chest(), SpellFx.ARCANE, 18, 1.6)
	await view.body.appear(speed)


func _turn_banner(event: BattleEvent) -> void:
	var text: String = Feel.banner_for(event, boss_id, _banner)
	if text == "":
		return
	_banner = text
	if _skipping or speed > 1.0:
		return
	banner_shown.emit(text)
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


## The health and status text over a unit, for scenarios.
func label_of(unit_id: int) -> String:
	return _views[unit_id].label_text()


## Test-hook helpers: change a view without playing an event.
func teleport(unit_id: int, point: Vector3) -> void:
	_views[unit_id].teleport_to(point)


func set_hp(unit_id: int, hp: int) -> void:
	_views[unit_id].set_hp(hp)


## Puts a unit's view exactly where the state says, with no animation (undo, staging).
func sync(unit: UnitState) -> void:
	var view: UnitView = _views[unit.id]
	view.teleport_to(_board_view.cell_to_world(unit.pos))
	view.set_hp(unit.hp)
	view.set_shield(unit.shield)
	view.set_statuses(unit.statuses.keys())
	view.body.rest()
	view.body.set_charging(unit.is_alive() and unit.has_windup())
	view.visible = unit.is_alive()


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
