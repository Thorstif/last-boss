class_name UnitView
extends Node3D
## A unit on the board: a placeholder block with a health bar and a status label above it. It only
## draws and animates; where the unit really is lives in the BattleState. The origin sits on
## the floor under the unit.

const STEP_SECONDS: float = 0.12
const BODY_SIZE: Vector3 = Vector3(0.6, 1.0, 0.6)
const LABEL_HEIGHT: float = 1.4
const BAR_HEIGHT: float = 1.3
## The bar texture's size in pixels; `BAR_PIXEL` turns it into board units (0.8 x 0.11).
const BAR_SIZE: Vector2i = Vector2i(100, 14)
const BAR_PIXEL: float = 0.008
const BAR_BACK: Color = Color(0.05, 0.04, 0.09, 0.9)
const BAR_FULL: Color = Color(0.35, 0.85, 0.45)
const BAR_HURT: Color = Color(1.0, 0.75, 0.25)
const BAR_LOW: Color = Color(0.95, 0.28, 0.25)
const BAR_SHIELD: Color = Color(0.45, 0.85, 1.0)
const DAMAGE_COLOR: Color = Color(1.0, 0.42, 0.32)
const HEAL_COLOR: Color = Color(0.45, 1.0, 0.55)
const POP_SECONDS: float = 0.8
## Veterans' labels are gold so encounter 6 reads as different at a glance.
const VETERAN_COLOR: Color = Color(1.0, 0.82, 0.35)
## Short enough that neighbouring units' labels do not run into each other.
const STATUS_SHORT: Dictionary[StringName, String] = {&"burning": "Burn", &"chilled": "Chill", &"taunted": "Taunt",
	&"rooted": "Root", &"stunned": "Stun"}

## One white strip shared by every health bar.
static var _bar_texture: ImageTexture

## Which unit this draws.
var unit_id: int = -1

var _max_hp: int = 1
var _hp: int = 1
var _statuses: Array[StringName] = []
var _shield: int = 0
var _body: MeshInstance3D
var _label: Label3D
var _bar_fill: Sprite3D
var _bar_shield: Sprite3D
var _tween: Tween


func setup(id: int, color: Color, max_hp: int, veteran: bool = false) -> void:
	unit_id = id
	_max_hp = max_hp
	_hp = max_hp
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = BODY_SIZE
	mesh.material = material
	_body = MeshInstance3D.new()
	_body.mesh = mesh
	_body.position.y = BODY_SIZE.y * 0.5
	add_child(_body)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.pixel_size = 0.01
	_label.font_size = 30
	_label.outline_size = 8
	_label.position.y = LABEL_HEIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM  # extra lines grow up, off the bar
	if veteran:
		_label.modulate = VETERAN_COLOR
	add_child(_label)
	add_child(_bar_sprite(BAR_BACK, 0))
	_bar_fill = _bar_sprite(BAR_FULL, 1)
	add_child(_bar_fill)
	_bar_shield = _bar_sprite(BAR_SHIELD, 2)
	add_child(_bar_shield)
	_refresh_label()


## Walks through `points` (floor positions) one after another at `speed` times normal, then
## returns.
func move_along(points: Array[Vector3], speed: float = 1.0) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_speed_scale(speed)
	for point: Vector3 in points:
		_tween.tween_property(self, "position", point, STEP_SECONDS)
	await _tween.finished


func teleport_to(point: Vector3) -> void:
	if _tween != null:
		_tween.kill()
	position = point


func set_hp(hp: int) -> void:
	_hp = hp
	_refresh_label()


func set_shield(value: int) -> void:
	_shield = value
	_refresh_label()


func add_status(status: StringName) -> void:
	if not _statuses.has(status):
		_statuses.append(status)
	_refresh_label()


func remove_status(status: StringName) -> void:
	_statuses.erase(status)
	_refresh_label()


## A number that rises off the unit and fades: "-5" for damage, "+5" for healing.
func pop_number(amount: int, heal: bool = false) -> void:
	var pop := Label3D.new()
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	pop.render_priority = 3
	pop.pixel_size = 0.01
	pop.font_size = 44
	pop.outline_size = 10
	pop.text = ("+%d" if heal else "-%d") % amount
	pop.modulate = HEAL_COLOR if heal else DAMAGE_COLOR
	pop.position.y = BAR_HEIGHT
	add_child(pop)
	var rise: Tween = create_tween().set_parallel()
	rise.tween_property(pop, "position:y", BAR_HEIGHT + 0.7, POP_SECONDS).set_ease(Tween.EASE_OUT)
	rise.tween_property(pop, "modulate:a", 0.0, POP_SECONDS).set_delay(POP_SECONDS * 0.4)
	rise.chain().tween_callback(pop.queue_free)


## A short pop so a hit reads even at a glance.
func flash() -> void:
	var pop: Tween = create_tween()
	_body.scale = Vector3.ONE * 1.3
	pop.tween_property(_body, "scale", Vector3.ONE, 0.18)


func die() -> void:
	visible = false


## What the label says right now: for scenarios and traces.
func label_text() -> String:
	return _label.text


func _refresh_label() -> void:
	var ratio: float = clampf(float(_hp) / maxf(_max_hp, 1), 0.0, 1.0)
	_set_bar(_bar_fill, ratio)
	_bar_fill.modulate = BAR_FULL if ratio > 0.6 else (BAR_HURT if ratio > 0.3 else BAR_LOW)
	_set_bar(_bar_shield, clampf(float(_shield) / maxf(_max_hp, 1), 0.0, 1.0))
	var text: String = "%d/%d" % [_hp, _max_hp]
	var tags: PackedStringArray = []
	if _shield > 0:
		tags.append("Shield %d" % _shield)
	for status: StringName in _statuses:
		tags.append(STATUS_SHORT.get(status, String(status).capitalize().left(5)))
	if not tags.is_empty():
		text += "\n" + " ".join(tags)
	_label.text = text


## One layer of the health bar: a camera-facing strip whose left edge stays put as it shrinks.
func _bar_sprite(color: Color, priority: int) -> Sprite3D:
	if _bar_texture == null:
		var image := Image.create(BAR_SIZE.x, BAR_SIZE.y, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_bar_texture = ImageTexture.create_from_image(image)
	var bar := Sprite3D.new()
	bar.texture = _bar_texture
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.no_depth_test = true
	bar.shaded = false
	bar.render_priority = priority
	bar.pixel_size = BAR_PIXEL
	bar.centered = false
	bar.offset = Vector2(-BAR_SIZE.x * 0.5, -BAR_SIZE.y * 0.5)
	bar.region_enabled = true
	bar.region_rect = Rect2(Vector2.ZERO, BAR_SIZE)
	bar.modulate = color
	bar.position.y = BAR_HEIGHT
	return bar


static func _set_bar(bar: Sprite3D, ratio: float) -> void:
	bar.visible = ratio > 0.0
	bar.region_rect = Rect2(0, 0, maxf(BAR_SIZE.x * ratio, 1.0), BAR_SIZE.y)
