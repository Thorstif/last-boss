extends SceneTree
## Bakes the KayKit animation clips the game uses into one small AnimationLibrary, so the web
## build carries a few clips instead of KayKit's whole set (about 7 MB of .glb files).
## Point it at the unpacked free "KayKit - Character Animations" pack (kept outside the repo):
##
##   godot --headless -s tools/bake_animations.gd -- "<KayKit_Character_Animations_1.1 folder>"
##
## Add a clip to CLIPS and run it again to use it. Figure plays them by name.

const OUT: String = "res://art/kaykit/animations/clips.res"
const RIG: String = "Animations/gltf/Rig_Medium/Rig_Medium_%s.glb"
## KayKit file (Rig_Medium_<file>.glb) -> clips taken from it.
const CLIPS: Dictionary[String, Array] = {
	"General": ["Idle_A", "Hit_A", "Death_A"],
	"MovementBasic": ["Walking_A"],
	"CombatMelee": ["Melee_1H_Attack_Chop", "Melee_Block_Hit"],
	"CombatRanged": ["Ranged_Bow_Idle", "Ranged_Bow_Release", "Ranged_Magic_Shoot"],
}
## Clips that repeat until something else plays.
const LOOPING: Array[String] = ["Idle_A", "Walking_A", "Ranged_Bow_Idle"]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: godot --headless -s tools/bake_animations.gd -- <KayKit_Character_Animations folder>")
		quit(1)
		return
	var library := AnimationLibrary.new()
	for file: String in CLIPS:
		var scene: Node = _load(args[0].path_join(RIG % file))
		var players: Array[Node] = scene.find_children("*", "AnimationPlayer", true, false) if scene != null else []
		if players.is_empty():
			push_error("no animations in %s" % file)
			quit(1)
			return
		var player := players[0] as AnimationPlayer
		for clip: String in CLIPS[file]:
			if not player.has_animation(clip):
				push_error("%s has no clip %s" % [file, clip])
				quit(1)
				return
			var animation: Animation = player.get_animation(clip).duplicate(true)
			animation.loop_mode = Animation.LOOP_LINEAR if LOOPING.has(clip) else Animation.LOOP_NONE
			library.add_animation(clip, animation)
		scene.free()
	var error: Error = ResourceSaver.save(library, OUT, ResourceSaver.FLAG_COMPRESS)
	print("wrote %s: %d clips (%s)" % [OUT, library.get_animation_list().size(), error_string(error)])
	quit(0 if error == OK else 1)


func _load(path: String) -> Node:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("cannot read %s" % path)
		return null
	return document.generate_scene(state)
