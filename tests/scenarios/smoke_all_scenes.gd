extends Scenario
## Loads every scene under SCENE_ROOTS, lets it run briefly, and records one step per scene.
## Any engine or script error raised while a scene loads or runs fails that step.
## Runtime errors only appear when a scene is actually reached, which is why this exists.

const SCENE_ROOTS: Array[String] = ["res://scenes"]
## Scenes that can't run standalone. Ask before adding to this list.
const SKIP: Array[String] = []
const RUN_FRAMES := 10


func run(ctx: ScenarioContext) -> void:
	var paths: Array[String] = []
	for root: String in SCENE_ROOTS:
		_collect_scenes(root, paths)
	paths.sort()
	if paths.is_empty():
		ctx.note("No .tscn files found under %s." % ", ".join(SCENE_ROOTS))
		return
	for path: String in paths:
		if path in SKIP:
			ctx.note("Skipped by list: %s" % path)
			continue
		var scene := await ctx.load_scene(path)
		if scene != null:
			await ctx.wait_frames(RUN_FRAMES)
		await ctx.step(path.trim_prefix("res://"))


func _collect_scenes(dir: String, into: Array[String]) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file_name: String in DirAccess.get_files_at(dir):
		if file_name.ends_with(".tscn"):
			into.append(dir.path_join(file_name))
	for sub: String in DirAccess.get_directories_at(dir):
		_collect_scenes(dir.path_join(sub), into)
