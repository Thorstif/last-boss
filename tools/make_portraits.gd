extends SceneTree
## Renders a head-and-shoulders portrait of every unit in `data/units/` from the same Figure the
## board uses (model, gear, team colours, idle pose), for the turn-order strip. It needs a real
## renderer, so run it without --headless:
##
##   godot -s tools/make_portraits.gd
##
## then `godot --headless --import`, and point each unit's `portrait` at its PNG. Run it again
## after changing a figure's look in `scenes/battle/figure.gd`.

const UNITS: String = "res://data/units/"
const OUT: String = "res://art/portraits/%s.png"
const SIZE: int = 128
## Where the camera aims, above the head bone (in figure heights), and how far back it stands.
const AIM_ABOVE: float = 0.14
const DISTANCE: float = 3.2
const FOV: float = 15.5
## The camera's turn off straight ahead (degrees), for a three-quarter view.
const TURN: float = 25.0
## Units whose frame needs nudging: the boss sits higher, its tall hat cropped by the top edge.
const AIM_EXTRA: Dictionary[StringName, float] = {&"archmage": -0.05}
const FOV_EXTRA: Dictionary[StringName, float] = {&"archmage": 2.0}


func _initialize() -> void:
	_render_all.call_deferred()


func _render_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/portraits"))
	for file: String in DirAccess.get_files_at(UNITS):
		if not file.ends_with(".tres"):
			continue
		var def := load(UNITS + file) as UnitDef
		if def != null:
			await _render(def)
	quit()


func _render(def: UnitDef) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	environment.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40.0, 30.0, 0.0)
	light.light_energy = 1.1
	viewport.add_child(light)
	var figure: Figure = Figure.build(def.id, def.color)
	viewport.add_child(figure)
	for _frame: int in 8:  # let the idle pose settle
		await process_frame
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	var head: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin
	var aim: Vector3 = head + Vector3.UP * (AIM_ABOVE + AIM_EXTRA.get(def.id, 0.0)) * figure.top
	var camera := Camera3D.new()
	camera.fov = FOV + FOV_EXTRA.get(def.id, 0.0)
	viewport.add_child(camera)
	var back := Vector3(sin(deg_to_rad(TURN)), 0.1, cos(deg_to_rad(TURN))).normalized()
	camera.look_at_from_position(aim + back * DISTANCE, aim)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUT % def.id))
	print("wrote ", OUT % def.id)
	viewport.queue_free()
