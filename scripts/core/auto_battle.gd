class_name AutoBattle
extends RefCounted
## A battle with the AI on both sides, for the balance simulator and the replay tests. The boss is
## played by the hero brain with a damage-only profile (the implementation guide's "scripted
## boss"): a crude stand-in for a person, good for comparing changes, not for absolute numbers.

## Battles still going after this many rounds are called a draw.
const MAX_ROUNDS: int = 30


## A copy of `boss_def` that the hero brain can play.
## TODO(review): this profile's weights are a guess at a sensible boss; see DECISIONS_TO_REVIEW.md.
static func scripted_boss(boss_def: UnitDef) -> UnitDef:
	var def: UnitDef = boss_def.duplicate()
	var profile := HeroProfile.new()
	profile.damage_weight = 1.0
	profile.kill_bonus = 5.0
	profile.preferred_range = 3
	profile.range_weight = 0.3
	profile.exposure_weight = 0.5
	profile.noise = 0.3
	def.ai_profile = profile
	return def


## Plays `state` to the end (or MAX_ROUNDS) and returns every event, in order.
static func play(state: BattleState, rng: RandomNumberGenerator) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = Rules.begin(state)
	while state.winner() == Team.NONE and state.round_number <= MAX_ROUNDS:
		events.append_array(HeroAI.play_turn(state, rng))
	return events
