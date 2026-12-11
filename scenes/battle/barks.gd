class_name Barks
extends RefCounted
## The Archmage's remarks, kept rare: each kind (a dodge, a multi-kill, a big hit...) at most once a
## fight, and lines take turns so the same quip does not come back fight after fight.
## TODO(review): which moments get a remark, and how rare; see DECISIONS_TO_REVIEW.md.

const DODGE: StringName = &"dodge"
const MULTI_KILL: StringName = &"multi_kill"
const HURT: StringName = &"hurt"
const LOW: StringName = &"low"
const LEGEND: StringName = &"legend"
const VICTORY: StringName = &"victory"
const DEFEAT: StringName = &"defeat"

var lore: LoreDef

## Kind -> lines said so far this run, to take turns.
var _said: Dictionary[StringName, int] = {}
## Kinds already said this fight.
var _this_fight: Dictionary[StringName, bool] = {}


func _init(lore_def: LoreDef = null) -> void:
	lore = lore_def


## A new fight: every kind may be said once more.
func new_fight() -> void:
	_this_fight.clear()


## The line for `kind`, or "" if there is none or that kind was already said this fight.
func line(kind: StringName) -> String:
	var lines: Array[String] = _lines(kind)
	if lines.is_empty() or _this_fight.has(kind):
		return ""
	_this_fight[kind] = true
	var count: int = _said.get(kind, 0)
	_said[kind] = count + 1
	return lines[count % lines.size()]


## A hero's last words, the same for the same name every time.
func last_words(hero_name: String) -> String:
	if lore == null or lore.last_words.is_empty() or hero_name == "":
		return ""
	return lore.last_words[absi(hash(hero_name)) % lore.last_words.size()]


func _lines(kind: StringName) -> Array[String]:
	if lore == null:
		return []
	match kind:
		DODGE:
			return lore.bark_dodge
		MULTI_KILL:
			return lore.bark_multi_kill
		HURT:
			return lore.bark_hurt
		LOW:
			return lore.bark_low
		LEGEND:
			return lore.bark_legend
		VICTORY:
			return lore.bark_victory
		DEFEAT:
			return lore.bark_defeat
	return []
