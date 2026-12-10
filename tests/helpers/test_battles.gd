class_name TestBattles
extends RefCounted
## Test helper: build a BattleState from a text picture, with the first turn already begun.
##   '.' floor  '#' wall  'P' pillar  (see TestBoards for the board part)
##   'B' the boss    'H' a plain hero (no AI)    'M' a second unit on the boss's side
##   'K' Knight    'R' Ranger    'C' Cleric: the real hero data, AI profile included
## Turn order: the boss first, then everyone else in reading order (left to right, top down).
## Unit ids follow the same order, so the boss is always id 0.


## The boss has the Archmage's real abilities, so tests exercise the shipped data.
static func boss_def() -> UnitDef:
	var def: UnitDef = _def(&"test_boss", 60, 6, 2, 2)
	def.abilities = (load("res://data/units/archmage.tres") as UnitDef).abilities
	return def


static func hero_def() -> UnitDef:
	return _def(&"test_hero", 20, 4, 0, 2)


static func from_text(rows: Array[String]) -> BattleState:
	var state := BattleState.new()
	state.board = TestBoards.from_text(rows)
	var boss_cell: Vector2i = Vector2i(-1, -1)
	var others: Array[UnitState] = []
	for y: int in rows.size():
		for x: int in rows[y].length():
			var cell := Vector2i(x, y)
			match rows[y][x]:
				"B":
					boss_cell = cell
				"H":
					others.append(UnitState.new(-1, hero_def(), Team.HERO, cell))
				"K", "R", "C":
					others.append(UnitState.new(-1, _hero_data(rows[y][x]), Team.HERO, cell))
				"M":
					others.append(UnitState.new(-1, boss_def(), Team.BOSS, cell))
	assert(boss_cell != Vector2i(-1, -1), "the picture needs a 'B' for the boss")
	state.units.append(UnitState.new(0, boss_def(), Team.BOSS, boss_cell))
	for unit: UnitState in others:
		unit.id = state.units.size()
		state.units.append(unit)
	for unit: UnitState in state.units:
		state.turn_order.append(unit.id)
	Rules.begin(state)
	return state


static func _hero_data(letter: String) -> UnitDef:
	var names: Dictionary[String, String] = {"K": "knight", "R": "ranger", "C": "cleric"}
	return load("res://data/units/%s.tres" % names[letter])


static func _def(
		def_id: StringName, max_hp: int, ap_per_turn: int, bank_max: int, move_rate: int) -> UnitDef:
	var def := UnitDef.new()
	def.id = def_id
	def.display_name = String(def_id)
	def.max_hp = max_hp
	def.ap_per_turn = ap_per_turn
	def.ap_bank_max = bank_max
	def.move_rate = move_rate
	return def
