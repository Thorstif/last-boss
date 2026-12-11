class_name HintBook
extends RefCounted
## One-line hints that each fire once, ever (the design's "teach through play"), and the few
## player settings, kept in a small JSON file. If Safari clears it the hints simply show again.

const TEXTS: Dictionary[StringName, String] = {
	&"windup": "Marked tiles are hit on that hero's next turn. Step off, or push the hero to cancel it.",
	&"taunted": "Taunted: single-target spells must aim at the Knight. Area spells still hit anyone.",
	&"ap_left": "Up to 2 unused AP carry into your next turn.",
	&"clump": "Heroes standing together are a Fireball target.",
	&"offer": "Each spell holds 2 upgrades. Passives are unlimited.",
	&"hero_tap": "Tap a hero to see where it can hit you next turn.",
	&"resolve": "Resolve: from round 7 every hero hit deals +1 more each round. Finish the fight.",
}

var _path: String
var _seen: Dictionary = {}


func _init(path: String) -> void:
	_path = path
	if not FileAccess.file_exists(_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
	if parsed is Dictionary:
		var hints: Variant = (parsed as Dictionary).get("hints_seen", {})
		if hints is Dictionary:
			_seen = hints


## The hint's text the first time it is asked for, and "" every time after.
func once(id: StringName) -> String:
	if _seen.has(String(id)) or not TEXTS.has(id):
		return ""
	_seen[String(id)] = true
	_save()
	return TEXTS[id]


## A stored setting other than hints (such as the hero-turn speed), or `default`.
func setting(key: String, default: Variant) -> Variant:
	if not FileAccess.file_exists(_path):
		return default
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
	return (parsed as Dictionary).get(key, default) if parsed is Dictionary else default


func set_setting(key: String, value: Variant) -> void:
	var data: Dictionary = _read()
	data[key] = value
	_write(data)


func has_seen(id: StringName) -> bool:
	return _seen.has(String(id))


## Forgets every hint, so they all show again.
func reset() -> void:
	_seen = {}
	_save()


func _save() -> void:
	var data: Dictionary = _read()
	data["hints_seen"] = _seen
	_write(data)


func _read() -> Dictionary:
	if not FileAccess.file_exists(_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
	return parsed if parsed is Dictionary else {}


func _write(data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))
