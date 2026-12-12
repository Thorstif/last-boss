class_name Figure
extends Node3D
## A unit's model: a KayKit character for its class (art/kaykit, CC0) holding its class's gear,
## with its cloak, tabard or robe repainted in the unit's team colour so it still matches its
## chip on the turn strip. The origin is at the feet; every figure faces the camera (+z), like
## miniatures turned toward the player. It idles on a loop and can play a few one-shot actions.
##
## Every KayKit model paints itself from one gradient atlas: an 8 x 4 grid of cells, one colour
## ramp each, and each region of a model (cape, robe, hat) samples its own cell. Repainting a cell
## (new hue, same shading) recolours that region alone; `LOOKS` lists which cells each class repaints.
##
## `paint` recolours the whole figure (a status tint, a white flash, a fade) and `warn` makes it
## glow red (low health). Glowing parts (the lich's eyes) keep their glow through both.
## TODO(review): which KayKit model, gear and repaint each class gets is my call
## (DECISIONS_TO_REVIEW.md, "KayKit models").

## KayKit characters are about 2.5 units tall; this makes them about one tile tall.
const MODEL_SCALE: float = 0.44
const ATLAS_GRID: Vector2i = Vector2i(8, 4)
## Stands for "the unit's team colour" in a look's `paint`.
const TEAM: Color = Color(0.0, 0.0, 0.0, 0.0)
const ANIMATIONS: AnimationLibrary = preload("res://art/kaykit/animations/Rig_Medium_General.glb")
const IDLE: StringName = &"Idle_A"
## One-shot actions -> KayKit animation.
const ACTIONS: Dictionary[StringName, StringName] = {&"cast": &"Throw", &"hit": &"Hit_A", &"die": &"Death_A"}
const KNIGHT: PackedScene = preload("res://art/kaykit/characters/Knight.glb")
const RANGER: PackedScene = preload("res://art/kaykit/characters/Ranger.glb")
const MAGE: PackedScene = preload("res://art/kaykit/characters/Mage.glb")
const LICH: PackedScene = preload("res://art/kaykit/characters/Skeleton_Mage.glb")
const SWORD: PackedScene = preload("res://art/kaykit/weapons/sword_1handed.gltf")
const SHIELD: PackedScene = preload("res://art/kaykit/weapons/shield_badge_color.gltf")
const BOW: PackedScene = preload("res://art/kaykit/weapons/bow_withString.gltf")
const STAFF: PackedScene = preload("res://art/kaykit/weapons/staff.gltf")
const LICH_STAFF: PackedScene = preload("res://art/kaykit/weapons/Skeleton_Staff.gltf")
## Per class: the model, gear per hand bone (`[scene, turn in degrees]`: KayKit's staffs hang
## upside down from an idle hand, its bow lies flat), parts to hide, atlas cells to repaint (TEAM
## for the team colour) and how tall it stands (for the health bar).
const LOOKS: Dictionary[StringName, Dictionary] = {
	&"knight": {"model": KNIGHT, "gear": {"handslot.r": [SWORD, Vector3.ZERO], "handslot.l": [SHIELD, Vector3.ZERO]},
		"hide": [], "paint": {Vector2i(0, 1): TEAM}, "top": 1.0},
	&"ranger": {"model": RANGER, "gear": {"handslot.l": [BOW, Vector3(90.0, 0.0, 0.0)]}, "hide": [],
		"paint": {Vector2i(0, 1): TEAM}, "top": 1.0},
	# The Adventurers' Mage, hatless, in a cream robe under a cape of the team's colour.
	&"cleric": {"model": MAGE, "gear": {"handslot.r": [STAFF, Vector3(150.0, 0.0, 35.0)]}, "hide": ["Mage_Hat"],
		"paint": {Vector2i(0, 1): Color(0.95, 0.92, 0.84), Vector2i(2, 1): TEAM,
			Vector2i(7, 1): Color(0.55, 0.42, 0.28)}, "top": 1.0},
	# The Skeletons' Mage: hat and robe in the team's colour.
	&"archmage": {"model": LICH, "gear": {"handslot.r": [LICH_STAFF, Vector3(150.0, 0.0, 35.0)]}, "hide": [],
		"paint": {Vector2i(2, 2): TEAM}, "top": 1.2},
}
## Unknown kinds: the Mage with its robe in the team colour.
const FALLBACK: Dictionary = {"model": MAGE, "gear": {}, "hide": [], "paint": {Vector2i(0, 1): TEAM}, "top": 1.0}
const FLASH_ENERGY: float = 1.6

## Repainted atlases, shared by every figure of the same class and colour.
static var _atlases: Dictionary[String, Texture2D] = {}

## How tall the figure stands, for placing the health bar above it (heroes 1, the boss more).
var top: float = 1.0

var _model: Node3D
var _player: AnimationPlayer
var _materials: Array[StandardMaterial3D] = []
var _glowing: Array[bool] = []
var _flash: float = 0.0
var _warn: float = 0.0


## Builds the figure for a unit kind (`UnitDef.id`) in team colour `color`.
static func build(kind: StringName, color: Color) -> Figure:
	var look: Dictionary = LOOKS.get(kind, FALLBACK)
	var figure := Figure.new()
	figure.name = "Figure"
	figure.top = look["top"]
	figure._model = (look["model"] as PackedScene).instantiate() as Node3D
	figure._model.scale = Vector3.ONE * MODEL_SCALE
	figure.add_child(figure._model)
	var skeleton: Skeleton3D = figure._model.find_children("*", "Skeleton3D", true, false)[0]
	var gear: Dictionary = look["gear"]
	for bone: String in gear:
		var hand := BoneAttachment3D.new()
		hand.bone_name = bone
		skeleton.add_child(hand)
		var held := (gear[bone][0] as PackedScene).instantiate() as Node3D
		held.rotation_degrees = gear[bone][1]
		hand.add_child(held)
	for part: String in look["hide"]:
		for node: Node in figure._model.find_children(part, "MeshInstance3D", true, false):
			(node as MeshInstance3D).visible = false
	figure._dress("%s|%s" % [kind, color.to_html()], look["paint"], color)
	figure._animate()
	return figure


## Recolours the figure: toward `tint` by `amount` (Chilled), then toward white by `flash`
## (a hit), at opacity `alpha` (a death fade; switch `transparent` on first).
func paint(tint: Color, amount: float, flash: float, alpha: float) -> void:
	var colour: Color = Color.WHITE.lerp(tint, amount)
	colour.a = alpha
	for material: StandardMaterial3D in _materials:
		material.albedo_color = colour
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


## Plays a one-shot action (`ACTIONS`: cast, hit, die) at `speed`, then idles again (except
## after dying: the fallen stay down until `idle`).
func act(action: StringName, speed: float = 1.0) -> void:
	if _player == null or not ACTIONS.has(action):
		return
	_player.clear_queue()
	_player.play(ACTIONS[action], 0.08, speed)
	if action != &"die":
		_player.queue(IDLE)


## Back to the idle loop at once.
func idle() -> void:
	if _player != null:
		_player.clear_queue()
		_player.play(IDLE)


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
	_materials.append(material)
	_glowing.append(glows)
	return material


func _glow() -> void:
	var energy: float = _flash * FLASH_ENERGY + _warn
	var colour: Color = Color.WHITE.lerp(UnitBody.LOW_COLOR, _warn / energy) if energy > 0.0 else Color.BLACK
	for index: int in _materials.size():
		if not _glowing[index]:
			_materials[index].emission = colour
			_materials[index].emission_energy_multiplier = energy


func _animate() -> void:
	_player = AnimationPlayer.new()
	_player.name = "Animation"
	_model.add_child(_player)
	_player.add_animation_library(&"", ANIMATIONS)
	ANIMATIONS.get_animation(IDLE).loop_mode = Animation.LOOP_LINEAR
	_player.play(IDLE)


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
