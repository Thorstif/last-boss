class_name Tether
extends Node3D
## A pulsing red line from a taunted unit to the one taunting it, chest to chest, following both
## as they move. It hides itself while either end is gone; the presenter frees it.

const COLOR: Color = Color(1.0, 0.3, 0.25, 0.85)
const THICKNESS: float = 0.09

var _from: UnitView
var _to: UnitView
var _line: MeshInstance3D
var _material: StandardMaterial3D
var _time: float = 0.0


func setup(from: UnitView, to: UnitView) -> void:
	_from = from
	_to = to
	var mesh := BoxMesh.new()
	mesh.size = Vector3(THICKNESS, THICKNESS, 1.0)
	_material = SpellFx.glow(COLOR)
	_line = MeshInstance3D.new()
	_line.mesh = mesh
	_line.material_override = _material
	add_child(_line)
	_follow()


func ends() -> Array[int]:
	return [_from.unit_id, _to.unit_id] if is_instance_valid(_from) and is_instance_valid(_to) else []


func _process(delta: float) -> void:
	_time += delta
	_material.albedo_color.a = COLOR.a * (0.55 + 0.45 * sin(_time * 5.0))
	_follow()


func _follow() -> void:
	if not is_instance_valid(_from) or not is_instance_valid(_to) or not _from.visible or not _to.visible:
		visible = false
		return
	var start: Vector3 = _from.chest()
	var end: Vector3 = _to.chest()
	var length: float = start.distance_to(end)
	visible = length > 0.05
	if not visible or not is_inside_tree():
		return
	global_position = (start + end) * 0.5
	look_at(end, Vector3.UP if absf((end - start).normalized().y) < 0.99 else Vector3.FORWARD)
	_line.scale = Vector3(1.0, 1.0, length)
