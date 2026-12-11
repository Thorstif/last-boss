class_name UnitView
extends Node3D
## A unit on the board: a placeholder block with a health and status label above it. It only
## draws and animates; where the unit really is lives in the BattleState. The origin sits on
## the floor under the unit.

const STEP_SECONDS: float = 0.12
const BODY_SIZE: Vector3 = Vector3(0.6, 1.0, 0.6)
const LABEL_HEIGHT: float = 1.45
## Veterans' labels are gold so encounter 6 reads as different at a glance.
const VETERAN_COLOR: Color = Color(1.0, 0.82, 0.35)
## Short enough that neighbouring units' labels do not run into each other.
const STATUS_SHORT: Dictionary[StringName, String] = {&"burning": "Burn", &"chilled": "Chill", &"taunted": "Taunt",
	&"rooted": "Root", &"stunned": "Stun"}

## Which unit this draws.
var unit_id: int = -1

var _max_hp: int = 1
var _hp: int = 1
var _statuses: Array[StringName] = []
var _shield: int = 0
var _body: MeshInstance3D
var _label: Label3D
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
	if veteran:
		_label.modulate = VETERAN_COLOR
	add_child(_label)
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
	var text: String = "%d/%d" % [_hp, _max_hp]
	var tags: PackedStringArray = []
	if _shield > 0:
		tags.append("Shield %d" % _shield)
	for status: StringName in _statuses:
		tags.append(STATUS_SHORT.get(status, String(status).capitalize().left(5)))
	if not tags.is_empty():
		text += "\n" + " ".join(tags)
	_label.text = text
