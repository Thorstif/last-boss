class_name UnitView
extends Node3D
## A unit on the board: a placeholder block for now. It only draws and animates; where the
## unit really is lives in the BattleState. The origin sits on the floor under the unit.

const STEP_SECONDS: float = 0.12
const BODY_SIZE: Vector3 = Vector3(0.6, 1.0, 0.6)

## Which unit this draws.
var unit_id: int = -1

var _tween: Tween


func setup(id: int, color: Color) -> void:
	unit_id = id
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = BODY_SIZE
	mesh.material = material
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.position.y = BODY_SIZE.y * 0.5
	add_child(body)


## Walks through `points` (floor positions) one after another, then returns.
func move_along(points: Array[Vector3]) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	for point: Vector3 in points:
		_tween.tween_property(self, "position", point, STEP_SECONDS)
	await _tween.finished
