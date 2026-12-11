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


## Plays the active hero's whole turn, including ending it, and returns everything that happened.
static func play_turn(state: BattleState, rng: RandomNumberGenerator) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	for _step: int in MAX_STEPS:
		var commands: Array[Command] = decide(state, rng)
		if commands.is_empty():
			break
		for command: Command in commands:
			events.append_array(Rules.apply(state, command))
	if state.winner() == Team.NONE:
		events.append_array(Rules.apply(state, Commands.end_turn(state.active().id)))
	return events


## The next commands the active hero should issue, or none to end its turn.
static func decide(state: BattleState, rng: RandomNumberGenerator) -> Array[Command]:
	var hero: UnitState = state.active()
	if hero == null or hero.def.ai_profile == null or state.winner() != Team.NONE:
		return []
	var profile: HeroProfile = hero.def.ai_profile
	var best: Array[Command] = []
	var best_score: float = score(state, state, [], hero.id) + _noise(profile, rng)
	var flood: FloodResult = Rules.movement_flood(state, hero)
	var tiles: Array[Vector2i] = [hero.pos]
	tiles.append_array(Grid.stoppable(flood, state.ally_cells(hero)))
	for tile: Vector2i in tiles:
		var moved: BattleState = state
		var move: Array[Command] = []
		if tile != hero.pos:
			var move_command: Command = Commands.move(hero.id, Grid.path_to(flood, tile))
			moved = state.clone()
			var move_events: Array[BattleEvent] = Rules.apply(moved, move_command)
			move.append(move_command)
			var move_score: float = score(state, moved, move_events, hero.id) + _noise(profile, rng)
			if move_score > best_score:
				best_score = move_score
				best = move
		for ability: AbilityDef in hero.def.abilities:
			var mover: UnitState = moved.unit(hero.id)
			if mover.cooldowns.get(ability.id, 0) > 0 or not mover.ap.can_afford(ability.ap_cost):
				continue
			for target: Vector2i in Targeting.valid_targets(moved, mover, ability):
				var cast: Command = Commands.cast(hero.id, ability.id, target)
				var after: BattleState = moved.clone()
				var events: Array[BattleEvent] = Rules.apply(after, cast)
				var total: float = score(state, after, events, hero.id) + _noise(profile, rng)
				if total > best_score:
					best_score = total
					best = move.duplicate()
					best.append(cast)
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
