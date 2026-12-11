class_name RunSave
extends RefCounted
## The autosave: the run, its log, and whether an upgrade pick is waiting, as JSON in user://.
## On the web that is browser storage, which private browsing blocks, so a missing or broken
## save is normal and simply means "no run to continue".


static func write(path: String, run: Run, log: RunLog, offer_pending: bool) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({
		"run": run.to_dict(), "log": log.to_dict(), "offer_pending": offer_pending,
	}))


## The saved data, or {} if there is none or it cannot be read.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or not (parsed as Dictionary).get("run") is Dictionary:
		return {}
	return parsed


static func clear(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
