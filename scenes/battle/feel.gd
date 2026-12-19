class_name Feel
extends RefCounted
## Game-feel settings, and the decisions behind the battle's juice: how hard a hit shakes, which
## wind-ups were dodged, which death ends the fight, when a turn banner shows. Pure functions
## over events, so they are unit-tested; EventPresenter and the views only act on the answers.

## Settings keys in the settings file (HintBook).
const SHAKE_KEY: String = "screen_shake"
const VIBRATION_KEY: String = "vibration"
const SOUND_KEY: String = "sound"
const MUSIC_KEY: String = "music"

## Hits this big or bigger freeze the action for a moment (hit-stop) and vibrate the phone.
const BIG_HIT: int = 5
## Floating numbers: font size for a 1-point hit, growth per point, and the cap.
const POP_BASE: int = 40
const POP_PER_POINT: int = 3
const POP_MAX: int = 76

## Rounds from the first hint of Resolve to the room at its most tense.
const TENSION_ROUNDS: float = 6.0

## Test hook: pretend the browser can (true) or cannot (false) vibrate; null asks the platform.
static var can_vibrate_override: Variant = null

## Screen shake and hit-stop. Off for players who find motion uncomfortable.
var shake: bool = true
## Short vibrations on hits and kills (Android browsers; iPhones ignore it).
var vibration: bool = true
## Sound effects, and the music (GameSounds plays both).
var sound: bool = true
var music: bool = true


static func from_settings(book: HintBook) -> Feel:
	var feel := Feel.new()
	feel.shake = bool(book.setting(SHAKE_KEY, true))
	feel.vibration = bool(book.setting(VIBRATION_KEY, true))
	feel.sound = bool(book.setting(SOUND_KEY, true))
	feel.music = bool(book.setting(MUSIC_KEY, true))
	return feel


## Whether this device can vibrate for the game at all. In a browser that takes the Vibration
## API: Android browsers have it; Safari never has, and iOS 26.5 closed the one way around that
## (a switch toggle's haptic tick), so on an iPhone there is no setting to offer.
static func can_vibrate() -> bool:
	if can_vibrate_override != null:
		return bool(can_vibrate_override)
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("typeof navigator.vibrate === 'function'", true))
	return OS.has_feature("mobile")


## A short vibration, if the player allows them (a no-op on desktops and iPhones), and the
## sound `sound` (GameSounds) to go with it, if any.
func buzz(milliseconds: int, sound: StringName = &"") -> void:
	if sound != &"":
		GameSounds.play(sound)
	if vibration:
		Input.vibrate_handheld(milliseconds)


## How hard the camera shakes for a hit of `amount` (0 to 1).
static func shake_for(amount: int) -> float:
	return clampf(0.12 + amount * 0.045, 0.0, 0.7)


## How long a hit of `amount` freezes the action, in seconds (0 for small hits).
static func hitstop_for(amount: int) -> float:
	if amount < BIG_HIT:
		return 0.0
	return clampf(0.04 + (amount - BIG_HIT) * 0.008, 0.04, 0.1)


## Font size of the number that pops off a unit hit or healed for `amount`.
static func pop_size(amount: int) -> int:
	return mini(POP_BASE + POP_PER_POINT * maxi(amount - 1, 0), POP_MAX)


## Indices of WINDUP_RESOLVED events whose wind-up meant harm but touched nobody: the boss stepped
## off the marked tiles. `abilities` maps ability id to its definition. A healing wind-up
## (Prayer) can never be dodged.
static func dodged(events: Array[BattleEvent], abilities: Dictionary) -> Array[int]:
	var found: Array[int] = []
	for index: int in events.size():
		var event: BattleEvent = events[index]
		if event.kind != BattleEvent.Kind.WINDUP_RESOLVED:
			continue
		var ability: AbilityDef = abilities.get(event.ref)
		if ability == null or not _harmful(ability):
			continue
		if not _landed(events, index):
			found.append(index)
	return found


## Whether the UNIT_DIED at `index` ends the fight: the battle ends before anyone's next turn.
static func is_final_blow(events: Array[BattleEvent], index: int) -> bool:
	if events[index].kind != BattleEvent.Kind.UNIT_DIED:
		return false
	for later: int in range(index + 1, events.size()):
		match events[later].kind:
			BattleEvent.Kind.BATTLE_ENDED:
				return true
			BattleEvent.Kind.UNIT_DIED:
				return false  # another death follows in the same blow; that one gets the moment
			BattleEvent.Kind.TURN_STARTED:
				return false
	return false


## The banner for a TURN_STARTED event, or "" for none: "Your turn" when the boss's turn comes
## round, "Heroes' turn" when the first hero after the boss starts. `last` is the banner shown
## before ("" at the start of a fight).
static func banner_for(event: BattleEvent, boss_id: int, last: String) -> String:
	if event.kind != BattleEvent.Kind.TURN_STARTED:
		return ""
	var wanted: String = "Your turn" if event.unit_id == boss_id else "Heroes' turn"
	return "" if wanted == last else wanted


## What a previewed command would do to each unit it touches, for the aiming preview:
## unit id -> {"damage": health lost, "shield": shield lost, "lethal": it would die}.
static func hit_preview(events: Array[BattleEvent]) -> Dictionary:
	var hits: Dictionary = {}
	for event: BattleEvent in events:
		var lost: int = 0
		var shield: int = 0
		match event.kind:
			BattleEvent.Kind.DAMAGE:
				lost = event.amount
			BattleEvent.Kind.SHIELD_CHANGED:
				shield = maxi(-event.amount, 0)
			BattleEvent.Kind.UNIT_DIED:
				pass
			_:
				continue
		if lost == 0 and shield == 0 and event.kind != BattleEvent.Kind.UNIT_DIED:
			continue
		var entry: Dictionary = hits.get(event.unit_id, {"damage": 0, "shield": 0, "lethal": false})
		entry["damage"] = int(entry["damage"]) + lost
		entry["shield"] = int(entry["shield"]) + shield
		if event.kind == BattleEvent.Kind.UNIT_DIED:
			entry["lethal"] = true
		hits[event.unit_id] = entry
	return hits


## Spells that kill several heroes at once: the index of the last UNIT_DIED of each such cast
## -> how many it killed. Only the boss's casts count; burn ticks and hero blows do not.
static func multi_kills(events: Array[BattleEvent], boss_id: int) -> Dictionary:
	var found: Dictionary = {}
	var casting: bool = false
	var kills: int = 0
	var last: int = -1
	for index: int in events.size():
		var event: BattleEvent = events[index]
		match event.kind:
			BattleEvent.Kind.ABILITY_CAST, BattleEvent.Kind.WINDUP_RESOLVED, \
					BattleEvent.Kind.TURN_STARTED, BattleEvent.Kind.TURN_ENDED:
				if kills >= 2:
					found[last] = kills
				casting = event.kind == BattleEvent.Kind.ABILITY_CAST and event.unit_id == boss_id
				kills = 0
			BattleEvent.Kind.UNIT_DIED:
				if casting and event.unit_id != boss_id:
					kills += 1
					last = index
	if kills >= 2:
		found[last] = kills
	return found


## Deaths that happen alone: the only fall of their blow (a cast, a wind-up, a turn's start or
## end), and not the fight's last. Those heroes get to say their last words.
static func lone_deaths(events: Array[BattleEvent], boss_id: int) -> Array[int]:
	var found: Array[int] = []
	var deaths: Array[int] = []
	for index: int in events.size():
		var event: BattleEvent = events[index]
		match event.kind:
			BattleEvent.Kind.ABILITY_CAST, BattleEvent.Kind.WINDUP_RESOLVED, \
					BattleEvent.Kind.TURN_STARTED, BattleEvent.Kind.TURN_ENDED:
				if deaths.size() == 1 and not is_final_blow(events, deaths[0]):
					found.append(deaths[0])
				deaths.clear()
			BattleEvent.Kind.UNIT_DIED:
				if event.unit_id != boss_id:
					deaths.append(index)
	if deaths.size() == 1 and not is_final_blow(events, deaths[0]):
		found.append(deaths[0])
	return found


## What a multi-kill is called on screen.
static func callout_for(kills: int) -> String:
	match kills:
		0, 1:
			return ""
		2:
			return "Double kill!"
		3:
			return "Triple kill!"
	return "Party wiped!"


## How tense the room looks in round `round_number` (0 calm to 1 at its worst): it starts warming
## as the Resolve warning appears and peaks a few rounds into Resolve.
static func tension(round_number: int) -> float:
	var start: int = Combat.RESOLVE_ROUND - TurnStrip.RESOLVE_WARNING
	return clampf(float(round_number - start) / TENSION_ROUNDS, 0.0, 1.0)


## A hero's walk in at the start of a fight: from `outside` tiles beyond the nearest door, through
## it, and along the board to `tile`. Every step is to a neighbouring tile.
static func entrance_walk(board: BoardDef, tile: Vector2i, outside: int) -> Array[Vector2i]:
	var door: Vector2i = tile
	for candidate: Vector2i in board.doors:
		if door == tile or Grid.distance(candidate, tile) < Grid.distance(door, tile):
			door = candidate
	var out := Vector2i(0, 1)
	for dir: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if not board.in_bounds(door + dir):
			out = dir
			break
	var walk: Array[Vector2i] = []
	for step: int in range(outside, 0, -1):
		walk.append(door + out * step)
	walk.append(door)
	var inside: Array[Vector2i] = Grid.path_to(Grid.flood(board, door, board.width * board.height), tile)
	if inside.is_empty() and tile != door:
		inside = [tile]  # no way round (it should not happen): it simply arrives
	walk.append_array(inside)
	return walk


## Whether the ability is meant to hurt (or push, root, stun) someone.
static func _harmful(ability: AbilityDef) -> bool:
	for effect: EffectDef in ability.effects:
		if effect.kind in [EffectDef.Kind.DAMAGE, EffectDef.Kind.PUSH, EffectDef.Kind.APPLY_STATUS]:
			return true
	return false


## Whether anything happened to anyone between a wind-up resolving and the next turn event.
static func _landed(events: Array[BattleEvent], index: int) -> bool:
	var source: int = events[index].unit_id
	for later: int in range(index + 1, events.size()):
		var event: BattleEvent = events[later]
		match event.kind:
			BattleEvent.Kind.TURN_STARTED, BattleEvent.Kind.TURN_ENDED, BattleEvent.Kind.WINDUP_RESOLVED:
				return false
			BattleEvent.Kind.DAMAGE, BattleEvent.Kind.UNIT_PUSHED:
				if event.source_id == source:
					return true
			BattleEvent.Kind.SHIELD_CHANGED, BattleEvent.Kind.STATUS_APPLIED, BattleEvent.Kind.STATUS_RESISTED:
				if event.unit_id != source:
					return true
	return false


## Whether two living heroes stand side by side (a Fireball could catch both).
static func heroes_adjacent(state: BattleState) -> bool:
	var heroes: Array[UnitState] = state.living(Team.HERO)
	for first: int in heroes.size():
		for second: int in range(first + 1, heroes.size()):
			if Grid.distance(heroes[first].pos, heroes[second].pos) <= 1:
				return true
	return false
