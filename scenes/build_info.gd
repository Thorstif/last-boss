class_name BuildInfo
extends RefCounted
## Which build this is, for the run log and the title screen. tools/export_web.sh writes
## res://build_info.json (git hash and date) before exporting; an editor run says "dev".

const PATH: String = "res://build_info.json"


static func version() -> String:
	if not FileAccess.file_exists(PATH):
		return "dev"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		return str((parsed as Dictionary).get("version", "dev"))
	return "dev"
