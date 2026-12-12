class_name Effects
extends RefCounted
## Applies an ability's effects. Shared by an immediate cast and by a wind-up resolving later, so
## the two can never disagree about what an ability does. Effects run in array order; that order
## is gameplay (damage then push differs from push then damage).

## `ref` of the DAMAGE event when a pushed unit slams into what stopped it; that event's `tiles`
## are [where it stopped, the tile it slammed into].
const SLAM: StringName = &"slam"


## Runs every effect of `ability`, cast by `caster` at `target`, on whoever stands in `tiles`.
static func apply(
		state: BattleState, caster: UnitState, ability: AbilityDef, target: Vector2i,
		tiles: Array[Vector2i], events: Array[BattleEvent]) -> void:
	var first_event: int = events.size()
	var origin: Vector2i = caster.pos
	# Conditions ask about the state before the cast, so an ability cannot satisfy its own check
	# (Fireball's Burning must not trigger Pyromaniac on the same hit).
	var had: Dictionary[int, Dictionary] = {}
	for unit: UnitState in state.units:
		had[unit.id] = unit.statuses.duplicate()
	var bonus: int = Combat.resolve_bonus(state) if caster.team == Team.HERO else 0
	var victims: Array[UnitState] = _units_in(state, caster, tiles, false)
	var friends: Array[UnitState] = _units_in(state, caster, tiles, true)
	for effect: EffectDef in ability.effects:
		var hit: Array[UnitState] = _meeting(victims, effect, had)
		match effect.kind:
			EffectDef.Kind.DAMAGE:
				for victim: UnitState in hit:
					Combat.damage(victim, effect.amount + bonus, caster.id, events)
			EffectDef.Kind.APPLY_STATUS:
				for victim: UnitState in hit:
					Combat.apply_status(victim, effect.status, effect.duration, caster.id, events)
			EffectDef.Kind.HEAL:
				var patients: Array[UnitState] = state.living(caster.team) if effect.to_all_allies else friends
				for friend: UnitState in patients:
					Combat.heal(friend, effect.amount, caster.id, events)
			EffectDef.Kind.REMOVE_STATUS:
				for friend: UnitState in friends:
					Combat.remove_status(friend, effect.status, events)
			EffectDef.Kind.TELEPORT:
				var moved := BattleEvent.make(BattleEvent.Kind.UNIT_TELEPORTED, caster.id)
				moved.tiles = [caster.pos, target]
				events.append(moved)
				caster.pos = target
			EffectDef.Kind.PUSH:
				_push(state, caster, hit, target, effect, events)
			EffectDef.Kind.CHAIN:
				_chain(state, caster, ability, victims, effect, events)
			EffectDef.Kind.BLAST_AT_ORIGIN:
				var around: Array[Vector2i] = Grid.square(state.board, origin, effect.reach)
				for victim: UnitState in _units_in(state, caster, around, false):
					Combat.damage(victim, effect.amount, caster.id, events)
			EffectDef.Kind.SPAWN_GROUND:
				_spawn_ground(state, caster, tiles, effect, events)
	_refund_kills(caster, events, first_event)


## The subset of `units` an effect applies to: all of them, or those that had its status.
static func _meeting(
		units: Array[UnitState], effect: EffectDef, had: Dictionary[int, Dictionary]) -> Array[UnitState]:
	if effect.only_if_status == &"":
		return units
	var found: Array[UnitState] = []
	for unit: UnitState in units:
		if had[unit.id].has(effect.only_if_status):
			found.append(unit)
	return found


## Living units standing in `tiles`, in unit order: the caster's own side if `friendly`,
## otherwise the other side.
static func _units_in(
		state: BattleState, caster: UnitState, tiles: Array[Vector2i],
		friendly: bool) -> Array[UnitState]:
	var found: Array[UnitState] = []
	for unit: UnitState in state.units:
		if unit.is_alive() and (unit.team == caster.team) == friendly and tiles.has(unit.pos):
			found.append(unit)
	return found


## Pushes each victim `effect.amount` tiles directly away from the caster along the lane, furthest
## first so a unit never runs into one that is about to move. A negative amount pulls towards the
## caster instead, nearest first. A victim stopped short by a wall, pillar or another unit slams
## into it and takes `blocked_damage` (a SLAM). A push or pull always cancels a declared wind-up.
static func _push(
		state: BattleState, caster: UnitState, victims: Array[UnitState], target: Vector2i,
		effect: EffectDef, events: Array[BattleEvent]) -> void:
	var dir: Vector2i = Targeting.direction(caster.pos, target)
	if dir == Vector2i.ZERO or effect.amount == 0:
		return
	var pulling: bool = effect.amount < 0
	var steps: int = absi(effect.amount)
	if pulling:
		dir = -dir
	var ordered: Array[UnitState] = victims.duplicate()
	ordered.sort_custom(func(a: UnitState, b: UnitState) -> bool:
		var gap_a: int = Grid.distance(caster.pos, a.pos)
		var gap_b: int = Grid.distance(caster.pos, b.pos)
		return gap_a < gap_b if pulling else gap_a > gap_b)
	for victim: UnitState in ordered:
		var from: Vector2i = victim.pos
		var moved: int = 0
		while moved < steps and Grid.can_step(state.board, victim.pos, dir) \
				and state.unit_at(victim.pos + dir) == null:
			victim.pos += dir
			moved += 1
		if moved > 0:
			var pushed := BattleEvent.make(BattleEvent.Kind.UNIT_PUSHED, victim.id)
			pushed.source_id = caster.id
			pushed.tiles = [from, victim.pos]
			pushed.amount = moved
			events.append(pushed)
			Combat.touch_ground(state, victim, victim.pos, events)
		Combat.cancel_windup(victim, events)
		if moved < steps:
			var slam_from: int = events.size()
			Combat.damage(victim, effect.blocked_damage, caster.id, events)
			for i: int in range(slam_from, events.size()):
				if events[i].kind == BattleEvent.Kind.DAMAGE:
					events[i].ref = SLAM
					events[i].tiles = [victim.pos, victim.pos + dir]


## Each enemy the ability hit passes half its direct damage to the nearest other enemy within
## `reach` that was not hit itself. Ties go to the lower unit id. No enemy is chained to twice.
static func _chain(
		state: BattleState, caster: UnitState, ability: AbilityDef, victims: Array[UnitState],
		effect: EffectDef, events: Array[BattleEvent]) -> void:
	var direct: int = 0
	for other: EffectDef in ability.effects:
		if other.kind == EffectDef.Kind.DAMAGE and other.only_if_status == &"":
			direct += other.amount
	@warning_ignore("integer_division")
	var half: int = direct / 2
	var struck: Array[UnitState] = victims.duplicate()
	for victim: UnitState in victims:
		var best: UnitState = null
		for other: UnitState in state.units:
			if not other.is_alive() or other.team == caster.team or struck.has(other):
				continue
			var gap: int = Grid.distance(victim.pos, other.pos)
			if gap <= effect.reach and (best == null or gap < Grid.distance(victim.pos, best.pos)):
				best = other
		if best != null:
			struck.append(best)
			Combat.damage(best, half, caster.id, events)


static func _spawn_ground(
		state: BattleState, caster: UnitState, tiles: Array[Vector2i], effect: EffectDef,
		events: Array[BattleEvent]) -> void:
	var placed: Array[Vector2i] = []
	for tile: Vector2i in tiles:
		if state.board.blocks_move(tile):
			continue
		var ground := GroundEffect.new()
		ground.status = effect.status
		ground.duration = effect.duration
		ground.turns_left = effect.lasts
		ground.source_id = caster.id
		state.ground[tile] = ground
		placed.append(tile)
	if not placed.is_empty():
		var added := BattleEvent.make(BattleEvent.Kind.GROUND_ADDED, caster.id)
		added.tiles = placed
		added.ref = effect.status
		events.append(added)


## Soul Siphon: AP back for every unit this cast killed.
static func _refund_kills(caster: UnitState, events: Array[BattleEvent], first_event: int) -> void:
	if caster.def.ap_per_kill <= 0:
		return
	var kills: int = 0
	for index: int in range(first_event, events.size()):
		if events[index].kind == BattleEvent.Kind.UNIT_DIED and events[index].source_id == caster.id:
			kills += 1
	if kills == 0:
		return
	var gained: int = caster.ap.gain(kills * caster.def.ap_per_kill)
	if gained > 0:
		var changed := BattleEvent.make(BattleEvent.Kind.AP_CHANGED, caster.id)
		changed.amount = gained
		changed.result = caster.ap.current
		events.append(changed)
