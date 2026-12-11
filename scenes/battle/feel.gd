class_name Feel
extends RefCounted
## Game-feel settings, and the decisions behind the battle's juice: how hard a hit shakes, which
## wind-ups were dodged, which death ends the fight, when a turn banner shows. Pure functions
## over events, so they are unit-tested; EventPresenter and the views only act on the answers.

## Settings keys in the settings file (HintBook).
const SHAKE_KEY: String = "screen_shake"
const VIBRATION_KEY: String = "vibration"

## Hits this big or bigger freeze the action for a moment (hit-stop) and vibrate the phone.
const BIG_HIT: int = 5
## Floating numbers: font size for a 1-point hit, growth per point, and the cap.
const POP_BASE: int = 40
const POP_PER_POINT: int = 3
const POP_MAX: int = 76

## Screen shake and hit-stop. Off for players who find motion uncomfortable.
var shake: bool = true
## Short vibrations on hits and kills (Android browsers; iPhones ignore it).
var vibration: bool = true


static func from_settings(book: HintBook) -> Feel:
	var feel := Feel.new()
	feel.shake = bool(book.setting(SHAKE_KEY, true))
	feel.vibration = bool(book.setting(VIBRATION_KEY, true))
	return feel


## A short vibration, if the player allows them (a no-op on desktops and iPhones).
func buzz(milliseconds: int) -> void:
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
