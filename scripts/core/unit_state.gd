class_name UnitState
extends RefCounted
## One unit's state inside one battle. Outside the state a unit is always its integer id:
## a UnitState reference is only valid for the BattleState it came from.

var id: int = -1
## Shared with every other state, never modified.
var def: UnitDef
var team: int = Team.NONE
var pos: Vector2i = Vector2i.ZERO
var hp: int = 0
var ap: ActionPointPool
## Own turns left before each ability can be cast again. Absent means ready.
var cooldowns: Dictionary[StringName, int] = {}
## Own turns left on each status. Absent means not afflicted.
var statuses: Dictionary[StringName, int] = {}
## Who taunted this unit, while it is Taunted. -1 otherwise.
var taunter: int = -1
## Damage absorbed before health is lost (Shielded).
var shield: int = 0
## Control statuses this unit cannot receive, with the turns of its own left to run.
var immune: Dictionary[StringName, int] = {}
## A declared wind-up, resolving at the start of this unit's next turn: the ability, the tile it was
## aimed at and the tiles it marks. Empty id means none.
var windup_ability: StringName = &""
var windup_target: Vector2i = Vector2i.ZERO
var windup_tiles: Array[Vector2i] = []
## Who this hero is: a name ("Brannoc"), a line about them (read after "who") and, for a legend
## back from a run they won, the fight they killed the boss in (0 otherwise). Flavour only; the
## rules never read these.
var hero_name: String = ""
var bio: String = ""
var legend_fight: int = 0


func _init(
		unit_id: int = -1, unit_def: UnitDef = null,
		unit_team: int = Team.NONE, tile: Vector2i = Vector2i.ZERO) -> void:
	id = unit_id
	def = unit_def
	team = unit_team
	pos = tile
	if unit_def != null:
		hp = unit_def.max_hp
		ap = ActionPointPool.new(unit_def.ap_per_turn, unit_def.ap_bank_max)


func is_alive() -> bool:
	return hp > 0


## Tiles per AP. Statuses such as Chilled will change this; everything reads it here.
func move_rate() -> int:
	var slow: int = Status.CHILL_SLOW if statuses.has(Status.CHILLED) else 0
	return maxi(1, def.move_rate - slow)


## One of this unit's abilities by id, or null.
func ability(ability_id: StringName) -> AbilityDef:
	for candidate: AbilityDef in def.abilities:
		if candidate.id == ability_id:
			return candidate
	return null


## Copies everything that can change; shares the definition.
func clone() -> UnitState:
	var copy := UnitState.new(id, def, team, pos)
	copy.hp = hp
	copy.ap = ap.clone()
	copy.cooldowns = cooldowns.duplicate()
	copy.statuses = statuses.duplicate()
	copy.taunter = taunter
	copy.shield = shield
	copy.immune = immune.duplicate()
	copy.windup_ability = windup_ability
	copy.windup_target = windup_target
	copy.windup_tiles = windup_tiles.duplicate()
	copy.hero_name = hero_name
	copy.bio = bio
	copy.legend_fight = legend_fight
	return copy


func has_windup() -> bool:
	return windup_ability != &""
