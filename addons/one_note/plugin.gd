@tool
extends EditorPlugin
## Registers the Sound, Sfx and Music autoloads and the one_note/sound_kit setting.

const SETTING := "one_note/sound_kit"
const DEFAULT_KIT := "res://sound_kit.tres"
const AUTOLOADS := ["Sound", "Sfx", "Music"]  # Sfx and Music use Sound, so it goes first
const FILES := ["sound_player.gd", "sfx.gd", "music.gd"]


func _enter_tree() -> void:
	# Property hints are not saved with the project, so re-add them every editor session.
	if not ProjectSettings.has_setting(SETTING):
		ProjectSettings.set_setting(SETTING, DEFAULT_KIT)
	ProjectSettings.set_initial_value(SETTING, DEFAULT_KIT)
	ProjectSettings.set_as_basic(SETTING, true)
	ProjectSettings.add_property_info({
		"name": SETTING,
		"type": TYPE_STRING,
		"hint": PROPERTY_HINT_FILE,
		"hint_string": "*.tres",
	})


func _enable_plugin() -> void:
	var dir := (get_script() as Script).resource_path.get_base_dir()
	for i in AUTOLOADS.size():
		add_autoload_singleton(AUTOLOADS[i], dir.path_join(FILES[i]))


func _disable_plugin() -> void:
	for autoload_name: String in AUTOLOADS:
		remove_autoload_singleton(autoload_name)
