class_name Figure
extends Node3D
## A unit's model: a KayKit character for its class (art/kaykit, CC0) holding its class's gear,
## with its cloak, tabard or robe repainted in the unit's team colour so it still matches its
## chip on the turn strip. The origin is at the feet; a new figure faces +z (toward the camera)
## until UnitBody turns it. It idles on a loop, walks, and plays its class's one-shot actions
## (KayKit Character Animations, baked into one library by tools/bake_animations.gd).
##
## Every KayKit model paints itself from one gradient atlas: an 8 x 4 grid of cells, one colour
## ramp each, and each region of a model (cape, robe, hat) samples its own cell. Repainting a cell
## (new hue, same shading) recolours that region alone; `LOOKS` lists which cells each class repaints.
##
## `paint` recolours the whole figure (a status tint, a white flash, a fade) and `warn` makes it
## glow red (low health). Glowing parts (the lich's eyes) keep their glow through both.
## TODO(review): which KayKit model, gear, clips and repaint each class gets is my call
## (DECISIONS_TO_REVIEW.md, "KayKit models").

## KayKit characters are about 2.5 units tall; this makes them about one tile tall.
const MODEL_SCALE: float = 0.44
## Heroes (every look without its own "size") stand this much bigger than that, and their health
## bars rise to match.
const HERO_SIZE: float = 1.1
const ATLAS_GRID: Vector2i = Vector2i(8, 4)
## Stands for "the unit's team colour" in a look's `paint`.
const TEAM: Color = Color(0.0, 0.0, 0.0, 0.0)
const ANIMATIONS: AnimationLibrary = preload("res://art/kaykit/animations/clips.res")
## How fast the walk cycle plays: steps from tile to tile are quick hops.
const WALK_SPEED: float = 2.5
## Each action's KayKit clip and where in it to start (seconds), so the blow or release lands as
## the spell's effect sets off. A class's `clips` override these.
const CLIPS: Dictionary[StringName, Array] = {&"idle": [&"Idle_A", 0.0], &"walk": [&"Walking_A", 0.0],
	&"cast": [&"Ranged_Magic_Shoot", 0.0], &"hit": [&"Hit_A", 0.0], &"die": [&"Death_A", 0.0]}
const KNIGHT: PackedScene = preload("res://art/kaykit/characters/Knight.glb")
const RANGER: PackedScene = preload("res://art/kaykit/characters/Ranger.glb")
const MAGE: PackedScene = preload("res://art/kaykit/characters/Mage.glb")
const LICH: PackedScene = preload("res://art/kaykit/characters/Skeleton_Mage.glb")
const SWORD: PackedScene = preload("res://art/kaykit/weapons/sword_1handed.gltf")
const SHIELD: PackedScene = preload("res://art/kaykit/weapons/shield_badge_color.gltf")
const BOW: PackedScene = preload("res://art/kaykit/weapons/bow_withString.gltf")
const STAFF: PackedScene = preload("res://art/kaykit/weapons/staff.gltf")
const LICH_STAFF: PackedScene = preload("res://art/kaykit/weapons/Skeleton_Staff.gltf")
## A staff held upright, head up, in the right hand (KayKit's own hold points it forward, which
## hangs it head-down from an idle hand).
const UPRIGHT: Vector3 = Vector3(-73.0, 164.0, -67.0)
## The shield sits on the outside of the forearm instead of around the fist.
const ON_FOREARM: Vector3 = Vector3(0.0, 0.0, 0.15)
## KayKit's bow, mounted as is, faces the wrong way in the hand: limbs curling back at the archer,
## string on the far side. Turned over along its length, the string faces the archer.
const BOW_TURNED: Vector3 = Vector3(0.0, 0.0, 180.0)
## The Skeletons' Mage hat (its own mesh units): the crown, which fits the skull, reaches out to
## `HAT_CROWN` and up to `HAT_BAND`; the brim is what lies further out, below `HAT_BRIM_TOP`; the
## cone rises above the band. Scaling the whole hat down would push the skull through the band.
const HAT_CROWN: float = 0.58
const HAT_BAND: float = 0.3
const HAT_BRIM_TOP: float = 0.2
const HAT_TIP: float = 0.85
## Per class: the model; gear per hand bone (`[scene, turn in degrees, offset]`); parts to hide;
## atlas cells to repaint (TEAM for the team colour); clips that differ from `CLIPS`; size
## (times one tile); where it stands on its tile (+z is toward the camera); how tall it stands
## (for the health bar); a hat to trim (`[part, brim, cone]`, see `trim_hat`).
const LOOKS: Dictionary[StringName, Dictionary] = {
	&"knight": {"model": KNIGHT, "paint": {Vector2i(0, 1): TEAM}, "gear": {
			"handslot.r": [SWORD, Vector3.ZERO, Vector3.ZERO], "handslot.l": [SHIELD, Vector3.ZERO, ON_FOREARM]},
		"clips": {&"cast": [&"Melee_1H_Attack_Chop", 0.35], &"hit": [&"Melee_Block_Hit", 0.0]}},
	# KayKit's bow clips: the bow rests low with its string up toward the body, and stands upright
	# at full draw, string between the archer and the bow.
	&"ranger": {"model": RANGER, "paint": {Vector2i(0, 1): TEAM},
		"gear": {"handslot.l": [BOW, BOW_TURNED, Vector3.ZERO]},
		"clips": {&"idle": [&"Ranged_Bow_Idle", 0.0], &"cast": [&"Ranged_Bow_Release", 0.0]}},
	# The Adventurers' Mage, hatless, in a cream robe under a cape of the team's colour, its staff's
	# green crystals turned holy gold.
	&"cleric": {"model": MAGE, "gear": {"handslot.r": [STAFF, UPRIGHT, Vector3.ZERO]}, "hide": ["Mage_Hat"],
		"paint": {Vector2i(0, 1): Color(0.95, 0.92, 0.84), Vector2i(2, 1): TEAM,
			Vector2i(7, 1): Color(0.55, 0.42, 0.28), Vector2i(6, 2): Color(1.0, 0.86, 0.42)}},
	# The Skeletons' Mage, a size up: hat and robe in the team's colour, the hat's brim and cone
	# trimmed so the hat sits a little smaller on the bigger figure.
	&"archmage": {"model": LICH, "gear": {"handslot.r": [LICH_STAFF, UPRIGHT, Vector3.ZERO]},
		"paint": {Vector2i(2, 2): TEAM}, "size": 1.3, "stand": Vector3(0.0, 0.0, 0.16), "top": 1.5,
		"hat": ["Skeleton_Mage_Hat", 0.6, 0.75]},
}
## Unknown kinds: the Mage with its robe in the team colour.
const FALLBACK: Dictionary = {"model": MAGE, "paint": {Vector2i(0, 1): TEAM}}
const FLASH_ENERGY: float = 1.6
## The soft edge light every figure gets over itself, so it stands off the floor.
const RIM_SHADER: Shader = preload("res://scenes/battle/rim.gdshader")

## Repainted atlases, shared by every figure of the same class and colour.
static var _atlases: Dictionary[String, Texture2D] = {}
## Trimmed hats, shared by every figure of the same class.
static var _hats: Dictionary[StringName, Mesh] = {}

## How tall the figure stands, for placing the health bar above it (heroes 1.1, the boss more).
var top: float = 1.0
## Where on its tile the figure stands, off the tile's centre (UnitBody places it there).
var stand: Vector3 = Vector3.ZERO

var _model: Node3D
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _clips: Dictionary[StringName, Array] = {}
var _walking: bool = false
var _materials: Array[StandardMaterial3D] = []
## The edge-light pass, chained after every one of the figure's materials (one per figure, so it
## fades with this figure alone).
var _rim: ShaderMaterial
var _glowing: Array[bool] = []
var _flash: float = 0.0
var _warn: float = 0.0
var _select: float = 0.0


## Builds the figure for a unit kind (`UnitDef.id`) in team colour `color`.
static func build(kind: StringName, color: Color) -> Figure:
	var look: Dictionary = LOOKS.get(kind, FALLBACK)
	var figure := Figure.new()
	figure.name = "Figure"
	figure.top = look.get("top", HERO_SIZE)
	figure.stand = look.get("stand", Vector3.ZERO)
	figure._clips = CLIPS.duplicate()
	figure._clips.merge(look.get("clips", {}) as Dictionary, true)
	figure._model = (look["model"] as PackedScene).instantiate() as Node3D
	figure._model.scale = Vector3.ONE * MODEL_SCALE * float(look.get("size", HERO_SIZE))
	figure.add_child(figure._model)
	var skeleton: Skeleton3D = figure._model.find_children("*", "Skeleton3D", true, false)[0]
	figure._skeleton = skeleton
	var gear: Dictionary = look.get("gear", {})
	for bone: String in gear:
		var hand := BoneAttachment3D.new()
		hand.bone_name = bone
		skeleton.add_child(hand)
		var held := (gear[bone][0] as PackedScene).instantiate() as Node3D
		held.rotation_degrees = gear[bone][1]
		held.position = gear[bone][2]
		hand.add_child(held)
	for part: String in look.get("hide", []):
		for node: Node in figure._model.find_children(part, "MeshInstance3D", true, false):
			(node as MeshInstance3D).visible = false
	if look.has("hat"):
		var trim: Array = look["hat"]
		for node: Node in figure._model.find_children(trim[0], "MeshInstance3D", true, false):
			var hat := node as MeshInstance3D
			if not _hats.has(kind):
				_hats[kind] = trim_hat(hat.mesh as ArrayMesh, trim[1], trim[2])
			hat.mesh = _hats[kind]
	figure._dress("%s|%s" % [kind, color.to_html()], look["paint"], color)
	figure._animate()
	return figure


## A copy of the Skeletons' Mage hat, smaller without touching the crown that fits the skull: the
## brim pulled in to `brim` of its width past the crown, the cone above the band `cone` as tall
## (and its tip as far off-centre). Normals are kept: the shapes only shift a little.
static func trim_hat(source: ArrayMesh, brim: float, cone: float) -> ArrayMesh:
	var trimmed := ArrayMesh.new()
	for surface: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i: int in vertices.size():
			var point: Vector3 = vertices[i]
			var across := Vector2(point.x, point.z)
			if point.y < HAT_BRIM_TOP and across.length() > HAT_CROWN:
				across = across.normalized() * (HAT_CROWN + (across.length() - HAT_CROWN) * brim)
			elif point.y > HAT_BAND:
				across *= lerpf(1.0, cone, clampf((point.y - HAT_BAND) / (HAT_TIP - HAT_BAND), 0.0, 1.0))
				point.y = HAT_BAND + (point.y - HAT_BAND) * cone
			vertices[i] = Vector3(across.x, point.y, across.y)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		trimmed.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays)
		trimmed.surface_set_material(surface, source.surface_get_material(surface))
	return trimmed


## Where the body lies on the floor now (between its hips and head): after the death clip, the
## spot it fell on, not where it stood.
func lying_point() -> Vector3:
	var hips: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("hips")).origin
	var head: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("head")).origin
	var middle: Vector3 = hips.lerp(head, 0.5)
	return Vector3(middle.x, 0.0, middle.z)


## Recolours the figure: toward `tint` by `amount` (Chilled), then toward white by `flash`
## (a hit), at opacity `alpha` (a death fade; switch `transparent` on first).
func paint(tint: Color, amount: float, flash: float, alpha: float) -> void:
	var colour: Color = Color.WHITE.lerp(tint, amount)
	colour.a = alpha
	for material: StandardMaterial3D in _materials:
		material.albedo_color = colour
	if _rim != null:
		_rim.set_shader_parameter(&"alpha", alpha)
	_flash = flash
	_glow()


func set_transparent(on: bool) -> void:
	for material: StandardMaterial3D in _materials:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if on \
			else BaseMaterial3D.TRANSPARENCY_DISABLED


## Red glow over every part that does not already glow, at `energy` (0 for none).
func warn(energy: float) -> void:
	_warn = energy
	_glow()


## Blue selection glow over every part that does not already glow, at `energy` (0 for none).
func select(energy: float) -> void:
	_select = energy
	_glow()


## Plays a one-shot action (cast, hit, die) at `speed`, then idles again (except after dying:
## the fallen stay down until `idle`).
func act(action: StringName, speed: float = 1.0) -> void:
	if _player == null or not _clips.has(action):
		return
	_walking = false
	_player.clear_queue()
	_player.play(_clips[action][0], 0.08, speed)
	_player.seek(_clips[action][1], true)
	if action != &"die":
		_player.queue(_clips[&"idle"][0])


## Seconds an action's clip takes at normal speed (from where it starts).
func length(action: StringName) -> float:
	if not _clips.has(action):
		return 0.0
	return ANIMATIONS.get_animation(_clips[action][0]).length - float(_clips[action][1])


## Walks on the spot (UnitView moves it), or stops and idles.
func walk(on: bool) -> void:
	if _player == null or on == _walking:
		return
	_walking = on
	if on:
		_player.clear_queue()
		_player.play(_clips[&"walk"][0], 0.1, WALK_SPEED)
	else:
		_player.play(_clips[&"idle"][0], 0.15)


## Back to the idle loop at once.
func idle() -> void:
	if _player != null:
		_walking = false
		_player.clear_queue()
		_player.play(_clips[&"idle"][0])


## The clip an action plays for this class, for tests.
func clip(action: StringName) -> StringName:
	return _clips[action][0] if _clips.has(action) else &""


## The animation playing now ("" for none). For tests and traces.
func animation() -> StringName:
	return _player.current_animation if _player != null else &""


## How many visible model parts (meshes) the figure has, gear included. For tests.
func part_count() -> int:
	var count: int = 0
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		count += 1 if (node as MeshInstance3D).visible else 0
	return count


## The figure's own materials, one per KayKit material, glowing ones flagged. For tests.
func materials() -> Array[StandardMaterial3D]:
	return _materials


func glowing(index: int) -> bool:
	return _glowing[index]


## Gives every part a material of its own (so paint and warn touch this figure only) and the
## class's repainted atlas.
func _dress(key: String, cells: Dictionary, team: Color) -> void:
	var owned: Dictionary[Material, StandardMaterial3D] = {}
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface: int in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			if not owned.has(source):
				owned[source] = _own(source, key, cells, team)
			part.set_surface_override_material(surface, owned[source])
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _own(source: StandardMaterial3D, key: String, cells: Dictionary, team: Color) -> StandardMaterial3D:
	var material := source.duplicate() as StandardMaterial3D
	var glows: bool = source.emission_enabled
	if not glows and material.albedo_texture != null:
		if not _atlases.has(key):
			_atlases[key] = repaint(material.albedo_texture, cells, team)
		material.albedo_texture = _atlases[key]
	# Emission stays switched on (at no energy) so a flash never has to compile a new shader.
	material.emission_enabled = true
	if not glows:
		material.emission_energy_multiplier = 0.0
	if _rim == null:
		_rim = ShaderMaterial.new()
		_rim.shader = RIM_SHADER
	material.next_pass = _rim
	_materials.append(material)
	_glowing.append(glows)
	return material


func _glow() -> void:
	var flash: float = _flash * FLASH_ENERGY
	var energy: float = flash + _warn + _select
	var colour: Color = Color.BLACK
	if energy > 0.0:  # each glow's colour, weighted by how strongly it glows
		colour = (Color.WHITE * flash + UnitBody.LOW_COLOR * _warn + UnitBody.SELECT_COLOR * _select) / energy
	for index: int in _materials.size():
		if not _glowing[index]:
			_materials[index].emission = colour
			_materials[index].emission_energy_multiplier = energy


func _animate() -> void:
	_player = AnimationPlayer.new()
	_player.name = "Animation"
	_model.add_child(_player)
	_player.add_animation_library(&"", ANIMATIONS)
	_player.play(_clips[&"idle"][0])


## A copy of a KayKit atlas with `cells` (atlas cell -> colour, TEAM for `team`) repainted: each
## pixel takes the new hue and saturation and keeps its shading relative to the cell's brightest.
static func repaint(atlas: Texture2D, cells: Dictionary, team: Color) -> Texture2D:
	var image: Image = atlas.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.clear_mipmaps()  # repaint the full-size image only, then rebuild the smaller ones from it
	var size := Vector2i(image.get_width() / ATLAS_GRID.x, image.get_height() / ATLAS_GRID.y)
	for cell: Vector2i in cells:
		var target: Color = team if cells[cell] == TEAM else cells[cell]
		var origin := Vector2i(cell.x * size.x, cell.y * size.y)
		var brightest: float = 0.001
		for y: int in size.y:
			for x: int in size.x:
				brightest = maxf(brightest, image.get_pixel(origin.x + x, origin.y + y).v)
		for y: int in size.y:
			for x: int in size.x:
				var shade: float = image.get_pixel(origin.x + x, origin.y + y).v / brightest
				image.set_pixel(origin.x + x, origin.y + y,
					Color.from_hsv(target.h, target.s, clampf(target.v * shade, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
