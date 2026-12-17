class_name BattleTrace
## Plain-data pictures of a battle for scenario traces (`Battle.debug_state`): the board, the
## units, the wind-ups. Reads only; nothing here changes the battle.


## The board's size, throne, doors and pillars.
static func board(def: BoardDef) -> Dictionary:
	var pillars: Array = []
	for y: int in def.height:
		for x: int in def.width:
			if def.tile_at(Vector2i(x, y)) == BoardDef.Tile.PILLAR:
				pillars.append([x, y])
	var doors: Array = []
	for door: Vector2i in def.doors:
		doors.append([door.x, door.y])
	return {
		"width": def.width,
		"height": def.height,
		"throne": [def.throne.x, def.throne.y],
		"doors": doors,
		"pillars": pillars,
	}


## Every unit, living or not, in id order.
static func units(state: BattleState) -> Array:
	var found: Array = []
	for unit: UnitState in state.units:
		found.append({
			"id": unit.id,
			"name": unit.def.display_name,
			"team": unit.team,
			"cell": [unit.pos.x, unit.pos.y],
			"hp": unit.hp,
			"statuses": unit.statuses.duplicate(),
			"shield": unit.shield,
			"trait": unit.def.trait_name,
			"hero_name": unit.hero_name,
		})
	return found


## Units whose wind-up aura is showing.
static func charging(state: BattleState) -> Array:
	var found: Array = []
	for unit: UnitState in state.units:
		if unit.has_windup():
			found.append(unit.id)
	return found


## Each living unit's declared wind-up: who, which ability, which tiles.
static func windups(state: BattleState) -> Array:
	var found: Array = []
	for unit: UnitState in state.units:
		if unit.is_alive() and unit.has_windup():
			var tiles: Array = []
			for tile: Vector2i in unit.windup_tiles:
				tiles.append([tile.x, tile.y])
			found.append({"unit": unit.id, "ability": String(unit.windup_ability), "tiles": tiles})
	return found
