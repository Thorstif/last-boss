class_name HeroAI
extends RefCounted
## Utility-scoring hero AI. One decision step lists every candidate for the active hero, which
## is to move to a reachable tile (or stay), then optionally use an affordable ability on a valid
## target. Each is scored by applying it to a copy of the battle state and weighing the result
## with the hero's HeroProfile. The best wins, after a little seeded noise.
##
## Pure and deterministic: all randomness comes from the rng passed in. Each decision is made
## with the board as it stands, so a hero that acts late knows what the others already did.

## A hero never takes more decisions than this in one turn, so a scoring quirk cannot loop.
const MAX_STEPS: int = 6
## A healing wind-up is declared only when it would restore at least this much health in total.
const MIN_WINDUP_HEAL: int = 8
## What a declared wind-up is worth against doing the same now: it lands a round later, and the
## boss sees the marked tiles and can step off them (or stun the hero).
## TODO(review): a guess; the simulator lands about half of them. See DECISIONS_TO_REVIEW.md.
const WINDUP_DISCOUNT: float = 0.5


## Plays the active hero's whole turn, including ending it, and returns everything that happened.
static func play_turn(state: BattleState, rng: RandomNumberGenerator) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var hero_id: int = state.active().id
	for _step: int in MAX_STEPS:
		var commands: Array[Command] = decide(state, rng)
		if commands.is_empty():
			break
		for command: Command in commands:
			events.append_array(Rules.apply(state, command))
		if state.active().id != hero_id:
			break  # declaring a wind-up ended the turn
	if state.winner() == Team.NONE and state.active().id == hero_id:
		events.append_array(Rules.apply(state, Commands.end_turn(hero_id)))
	return events


## The next commands the active hero should issue, or none to end its turn.
static func decide(state: BattleState, rng: RandomNumberGenerator) -> Array[Command]:
	var hero: UnitState = state.active()
	if hero == null or hero.def.ai_profile == null or state.winner() != Team.NONE:
		return []
	var profile: HeroProfile = hero.def.ai_profile
	var declaration: Array[Command] = _windup_declaration(state, hero)
	if not declaration.is_empty():
		return declaration
	var stay_score: float = score(state, state, [], hero.id)
	var best: Array[Command] = []
	var best_score: float = stay_score + _noise(profile, rng)
	var could_act: bool = false
	var declarations: Array[Array] = []  # [move, score, declare command]
	var flood: FloodResult = Rules.movement_flood(state, hero)
	var tiles: Array[Vector2i] = [hero.pos]
	tiles.append_array(Grid.stoppable(flood, state.ally_cells(hero)))
	for tile: Vector2i in tiles:
		var moved: BattleState = state
		var move: Array[Command] = []
		var here: float = stay_score
		if tile != hero.pos:
			var move_command: Command = Commands.move(hero.id, Grid.path_to(flood, tile))
			moved = state.clone()
			var move_events: Array[BattleEvent] = Rules.apply(moved, move_command)
			move.append(move_command)
			here = score(state, moved, move_events, hero.id)
			var move_score: float = here + _noise(profile, rng)
			if move_score > best_score:
				best_score = move_score
				best = move
		for option: Array in _windups_from(moved, moved.unit(hero.id)):
			declarations.append([move, here + option[1], option[0]])
		for ability: AbilityDef in hero.def.abilities:
			var mover: UnitState = moved.unit(hero.id)
			if ability.is_windup or mover.cooldowns.get(ability.id, 0) > 0 \
					or not mover.ap.can_afford(ability.ap_cost):
				continue
			for target: Vector2i in Targeting.valid_targets(moved, mover, ability):
				var cast: Command = Commands.cast(hero.id, ability.id, target)
				if Rules.illegal_reason(moved, cast) != "":
					continue  # e.g. a Rooted caster's teleport: targetable, but refused
				could_act = true
				var after: BattleState = moved.clone()
				var events: Array[BattleEvent] = Rules.apply(after, cast)
				var total: float = score(state, after, events, hero.id) + _noise(profile, rng)
				if total > best_score:
					best_score = total
					best = move.duplicate()
					best.append(cast)
	if not could_act:
		# Nobody to attack or heal from any reachable tile this step: rather than only walking,
		# walk into line and wind up. (With a target in reach the hero attacks, which also beats
		# winding up when its AP buys two attacks; one-step scoring cannot see that.)
		for option: Array in declarations:
			var declared: float = float(option[1]) + _noise(profile, rng)
			if declared > best_score:
				best_score = declared
				best = (option[0] as Array[Command]).duplicate()
				best.append(option[2])
	if best.is_empty():
		# About to end the turn with AP to spare: a wind-up uses it rather than wasting it.
		return _windup_declaration(state, hero, true)
	return best


## How good `after` is for the hero `hero_id`, given the `events` that led from `before`.
## Higher is better. Public so tests can compare positions directly.
static func score(
		before: BattleState, after: BattleState, events: Array[BattleEvent], hero_id: int) -> float:
	var hero: UnitState = after.unit(hero_id)
	var profile: HeroProfile = hero.def.ai_profile
	if profile == null:
		return 0.0
	var total: float = 0.0
	for event: BattleEvent in events:
		if event.source_id != hero_id:
			continue
		if event.kind == BattleEvent.Kind.DAMAGE:
			total += profile.damage_weight * event.amount
			if event.result == 0:
				total += profile.kill_bonus
		elif event.kind == BattleEvent.Kind.STATUS_APPLIED and event.ref == Status.TAUNTED:
			if not before.unit(event.unit_id).statuses.has(Status.TAUNTED):
				total += profile.taunt_weight * _exposed_allies(after, hero, after.unit(event.unit_id))
		elif event.kind == BattleEvent.Kind.HEAL:
			total += profile.heal_weight * event.amount
			var patient: UnitState = before.unit(event.unit_id)
			if float(patient.hp) < profile.dying_fraction * patient.def.max_hp:
				total += profile.save_bonus
	var foes: Array[UnitState] = after.living(Team.BOSS if hero.team == Team.HERO else Team.HERO)
	if foes.is_empty():
		return total
	var nearest: UnitState = foes[0]
	for foe: UnitState in foes:
		if Grid.distance(foe.pos, hero.pos) < Grid.distance(nearest.pos, hero.pos):
			nearest = foe
	var gap: int = Grid.distance(nearest.pos, hero.pos)
	total -= profile.range_weight * absi(gap - profile.preferred_range)
	total += profile.protection_weight * _screening(after, hero, nearest)
	if Grid.has_sight(after.board, nearest.pos, hero.pos) and gap <= _reach(nearest):
		total -= profile.exposure_weight
	total -= profile.clump_penalty * _neighbours(after, hero)
	if after.ground.has(hero.pos):
		total -= profile.hazard_penalty
	if _windup_lined_up(after, hero, nearest):
		total += profile.windup_weight
	return total


## The wind-up rule: declare one that is off cooldown and would hit the boss where it stands (a
## healing wind-up: would restore enough health). Declaring ends the turn, so it is declared with
## exactly its cost left, or, with `spare_ap`, whenever the hero would otherwise end its turn.
static func _windup_declaration(
		state: BattleState, hero: UnitState, spare_ap: bool = false) -> Array[Command]:
	for ability: AbilityDef in hero.def.abilities:
		if not ability.is_windup or hero.has_windup() or hero.cooldowns.get(ability.id, 0) > 0:
			continue
		var affordable: bool = hero.ap.can_afford(ability.ap_cost) if spare_ap \
				else hero.ap.current == ability.ap_cost
		if not affordable:
			continue
		if ability.shape == AbilityDef.Shape.LINE:
			for foe: UnitState in state.living(Team.BOSS if hero.team == Team.HERO else Team.HERO):
				if Targeting.is_valid(state, hero, ability, foe.pos):
					return [Commands.declare_windup(hero.id, ability.id, foe.pos)]
		elif ability.shape == AbilityDef.Shape.SELF and _heal_value(state, hero, ability) >= MIN_WINDUP_HEAL:
			return [Commands.declare_windup(hero.id, ability.id, hero.pos)]
	return []


## Every wind-up `hero` could declare where it stands, as [command, value] pairs: what it would
## do, discounted for landing later or not at all. Only those that leave less than a whole
## attack's or heal's AP unspent, since declaring ends the turn.
static func _windups_from(state: BattleState, hero: UnitState) -> Array[Array]:
	var found: Array[Array] = []
	var profile: HeroProfile = hero.def.ai_profile
	if hero.has_windup():
		return found
	for ability: AbilityDef in hero.def.abilities:
		if not ability.is_windup or hero.cooldowns.get(ability.id, 0) > 0 \
				or not hero.ap.can_afford(ability.ap_cost):
			continue
		var left: int = hero.ap.current - ability.ap_cost
		if left >= _cheapest_action(hero):
			continue  # never declare away the AP for a whole attack or heal
		if ability.shape == AbilityDef.Shape.LINE:
			for foe: UnitState in state.living(Team.BOSS if hero.team == Team.HERO else Team.HERO):
				if Targeting.is_valid(state, hero, ability, foe.pos):
					found.append([Commands.declare_windup(hero.id, ability.id, foe.pos),
						WINDUP_DISCOUNT * profile.damage_weight * _damage_of(ability)])
					break
		elif ability.shape == AbilityDef.Shape.SELF:
			var healed: int = _heal_value(state, hero, ability)
			if healed >= MIN_WINDUP_HEAL:
				found.append([Commands.declare_windup(hero.id, ability.id, hero.pos),
					WINDUP_DISCOUNT * profile.heal_weight * healed])
	return found


## The AP cost of the cheapest ready ability that is not a wind-up (a large number if none is).
static func _cheapest_action(hero: UnitState) -> int:
	var cheapest: int = 1_000
	for ability: AbilityDef in hero.def.abilities:
		if not ability.is_windup and hero.cooldowns.get(ability.id, 0) == 0:
			cheapest = mini(cheapest, ability.ap_cost)
	return cheapest


## The damage an ability's unconditional damage effects deal to one target.
static func _damage_of(ability: AbilityDef) -> int:
	var total: int = 0
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.DAMAGE and effect.only_if_status == &"":
			total += effect.amount
	return total


## Whether some ready line wind-up of `hero` would catch `foe` where it stands now.
static func _windup_lined_up(state: BattleState, hero: UnitState, foe: UnitState) -> bool:
	for ability: AbilityDef in hero.def.abilities:
		if ability.is_windup and ability.shape == AbilityDef.Shape.LINE \
				and hero.cooldowns.get(ability.id, 0) == 0 \
				and Targeting.is_valid(state, hero, ability, foe.pos):
			return true
	return false


## Health a healing ability that reaches the whole side would restore right now.
static func _heal_value(state: BattleState, hero: UnitState, ability: AbilityDef) -> int:
	var total: int = 0
	for effect: EffectDef in ability.effects:
		if effect.kind == EffectDef.Kind.HEAL and effect.to_all_allies:
			for ally: UnitState in state.living(hero.team):
				total += mini(effect.amount, ally.def.max_hp - ally.hp)
	return total


## How much nearer to `foe` the hero stands than the weakest ally, clamped to +-3.
static func _screening(state: BattleState, hero: UnitState, foe: UnitState) -> float:
	var weakest: UnitState = null
	for ally: UnitState in state.living(hero.team):
		if ally != hero and (weakest == null or _fraction(ally) < _fraction(weakest)):
			weakest = ally
	if weakest == null:
		return 0.0
	var lead: int = Grid.distance(foe.pos, weakest.pos) - Grid.distance(foe.pos, hero.pos)
	return clampf(float(lead), -3.0, 3.0)


## 1.0 if some ally of `hero` stands in `foe`'s sight and reach (someone worth protecting), else 0.
static func _exposed_allies(state: BattleState, hero: UnitState, foe: UnitState) -> float:
	for ally: UnitState in state.living(hero.team):
		if ally != hero and Grid.distance(foe.pos, ally.pos) <= _reach(foe) \
				and Grid.has_sight(state.board, foe.pos, ally.pos):
			return 1.0
	return 0.0


static func _fraction(unit: UnitState) -> float:
	return float(unit.hp) / float(unit.def.max_hp)


## The furthest any of `unit`'s abilities reaches.
static func _reach(unit: UnitState) -> int:
	var furthest: int = 1
	for ability: AbilityDef in unit.def.abilities:
		if ability.shape != AbilityDef.Shape.SELF:
			furthest = maxi(furthest, ability.cast_range)
	return furthest


static func _neighbours(state: BattleState, hero: UnitState) -> int:
	var count: int = 0
	for ally: UnitState in state.living(hero.team):
		if ally != hero and Grid.distance(ally.pos, hero.pos) <= 1:
			count += 1
	return count


static func _noise(profile: HeroProfile, rng: RandomNumberGenerator) -> float:
	return rng.randf_range(-profile.noise, profile.noise) if profile.noise > 0.0 else 0.0
