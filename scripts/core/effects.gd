class_name Effects
extends RefCounted
## Applies an ability's effects. Shared by an immediate cast and by a wind-up resolving later, so
## the two can never disagree about what an ability does.


## Runs every effect of `ability`, cast by `caster` at `target`, on whoever stands in `tiles`.
static func apply(
		state: BattleState, caster: UnitState, ability: AbilityDef, target: Vector2i,
		tiles: Array[Vector2i], events: Array[BattleEvent]) -> void:
	var victims: Array[UnitState] = _units_in(state, caster, tiles, false)
	var friends: Array[UnitState] = _units_in(state, caster, tiles, true)
	for effect: EffectDef in ability.effects:
		match effect.kind:
			EffectDef.Kind.DAMAGE:
				for victim: UnitState in victims:
					Combat.damage(victim, effect.amount, caster.id, events)
			EffectDef.Kind.APPLY_STATUS:
				for victim: UnitState in victims:
					Combat.apply_status(victim, effect.status, effect.duration, caster.id, events)
			EffectDef.Kind.HEAL:
				var patients: Array[UnitState] = state.living(caster.team) if effect.to_all_allies else friends
				for friend: UnitState in patients:
					Combat.heal(friend, effect.amount, caster.id, events)
			EffectDef.Kind.TELEPORT:
				var moved := BattleEvent.make(BattleEvent.Kind.UNIT_TELEPORTED, caster.id)
				moved.tiles = [caster.pos, target]
				events.append(moved)
				caster.pos = target
			EffectDef.Kind.PUSH:
				_push(state, caster, victims, target, effect, events)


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
## first so a unit never runs into one that is about to move. A victim stopped short by a wall,
## pillar or another unit takes `blocked_damage`. A push always cancels a declared wind-up.
static func _push(
		state: BattleState, caster: UnitState, victims: Array[UnitState], target: Vector2i,
		effect: EffectDef, events: Array[BattleEvent]) -> void:
	var dir: Vector2i = Targeting.direction(caster.pos, target)
	if dir == Vector2i.ZERO:
		return
	var ordered: Array[UnitState] = victims.duplicate()
	ordered.sort_custom(func(a: UnitState, b: UnitState) -> bool:
		return Grid.distance(caster.pos, a.pos) > Grid.distance(caster.pos, b.pos))
	for victim: UnitState in ordered:
		var from: Vector2i = victim.pos
		var moved: int = 0
		while moved < effect.amount and Grid.can_step(state.board, victim.pos, dir) \
				and state.unit_at(victim.pos + dir) == null:
			victim.pos += dir
			moved += 1
		if moved > 0:
			var pushed := BattleEvent.make(BattleEvent.Kind.UNIT_PUSHED, victim.id)
			pushed.source_id = caster.id
			pushed.tiles = [from, victim.pos]
			pushed.amount = moved
			events.append(pushed)
		Combat.cancel_windup(victim, events)
		if moved < effect.amount:
			Combat.damage(victim, effect.blocked_damage, caster.id, events)
