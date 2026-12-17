class_name LairDressing
extends Node3D
## Set dressing that makes the room read as a lair without touching play: KayKit wall torches
## (art/kaykit, CC0) that flicker and pool warm light on the floor, and a stone arch over the hero
## doors. Nothing here stands on a walkable tile or hides one. The torch light is faked (an
## additive glow on the floor and around the flame) because real lights cost too much on a phone
## browser. An iron portcullis hangs in the arch: up while the heroes file in, then it slams shut
## behind them (`set_gate`). It stands in the gateway (`BoardDef.doors`, wall to the rules), just
## behind the wall's face, so it never hides a floor tile.
## TODO(review): torches, the arch and the portcullis are my call (DECISIONS_TO_REVIEW.md,
## "KayKit models").

const TORCH: PackedScene = preload("res://art/kaykit/dungeon/torch_mounted.gltf")
## KayKit's mounted torch is about 1 unit tall; this makes it about a third of a wall.
const TORCH_SCALE: float = 0.4
## Its bracket's height on the wall, and its flame's height above that (KayKit units x scale).
const TORCH_HEIGHT: float = 0.62
const FLAME_HEIGHT: float = 0.6 * TORCH_SCALE
const POOL_COLOR: Color = Color(1.0, 0.6, 0.3, 0.2)
const HALO_COLOR: Color = Color(1.0, 0.6, 0.25, 0.55)
const POOL_SIZE: float = 2.6
const HALO_SIZE: float = 0.7
const ARCH_COLOR: Color = Color(0.12, 0.13, 0.19)
const KEYSTONE: Color = Color(0.42, 0.42, 0.5)
const IRON: Color = Color(0.38, 0.38, 0.45)
## The portcullis: bars this far apart and this thick, hanging from just under the lintel.
const BAR_SPACING: float = 0.24
const BAR_WIDTH: float = 0.06
const SPIKE_LENGTH: float = 0.12
## How far the portcullis stands in front of the gateway's middle, toward the room: the wall's
## face is at 0.5, so it sits a little back in the opening.
const GATE_INSET: float = 0.36

## Per torch: the halo round its flame, the floor glow and the halo materials, and a phase so
## they flicker apart.
var _flames: Array[MeshInstance3D] = []
var _pools: Array[StandardMaterial3D] = []
var _halos: Array[StandardMaterial3D] = []
var _time: float = 0.0
## The portcullis, hanging from its top edge: scaled to nothing while it is up (inside the
## wall over the arch), to full length when down.
var _gate: Node3D
var _gate_width: float = 0.0
var _drop: Tween


## Places the dressing for `board`. `world_of` is BoardView.cell_to_world.
func dress(board: BoardDef, world_of: Callable) -> void:
	for child: Node in get_children():
		child.queue_free()
	_flames.clear()
	_pools.clear()
	_halos.clear()
	_gate = null
	_gate_width = 0.0
	for spot: Array in torch_spots(board):
		_add_torch(world_of, spot[0], spot[1])
	if not board.doors.is_empty():
		_add_arch(board, world_of)


func torch_count() -> int:
	return _flames.size()


## Raises (`down` false) or drops the portcullis, over `seconds` (at once for 0). A drop
## falls faster and faster and lands with a jolt; returns once it has landed.
func set_gate(down: bool, seconds: float = 0.0) -> void:
	if _gate == null:
		return
	if _drop != null:
		_drop.kill()
	if not down or seconds <= 0.0:
		_gate.scale.y = 1.0 if down else 0.0
		_gate.visible = down
		return
	_gate.visible = true
	_drop = create_tween()
	_drop.tween_property(_gate, "scale:y", 1.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_drop.tween_property(_gate, "scale:y", 0.94, 0.05).set_ease(Tween.EASE_OUT)
	_drop.tween_property(_gate, "scale:y", 1.0, 0.08).set_ease(Tween.EASE_IN)
	await _drop.finished


## Whether the portcullis is down (shut), for tests and traces.
func gate_down() -> bool:
	return _gate != null and _gate.visible and _gate.scale.y > 0.99


## Where the portcullis meets the floor (the middle of its bottom edge).
func gate_foot() -> Vector3:
	return Vector3(_gate.position.x, 0.0, _gate.position.z) if _gate != null else Vector3.ZERO


## How wide the portcullis is (along x).
func gate_width() -> float:
	return _gate_width


## Where the torches go: `[wall cell, inward step]` pairs. Two on the far wall either side of
## the doors and two on each side wall, each on a wall with open floor in front of it.
static func torch_spots(board: BoardDef) -> Array:
	var spots: Array = []
	var far: int = board.height - 1
	var candidates: Array = [
		[Vector2i(1, far), Vector2i(0, -1)], [Vector2i(board.width - 2, far), Vector2i(0, -1)],
		[Vector2i(0, int(board.height * 0.4)), Vector2i(1, 0)],
		[Vector2i(board.width - 1, int(board.height * 0.4)), Vector2i(-1, 0)],
		[Vector2i(0, int(board.height * 0.75)), Vector2i(1, 0)],
		[Vector2i(board.width - 1, int(board.height * 0.75)), Vector2i(-1, 0)],
	]
	for candidate: Array in candidates:
		var wall: Vector2i = candidate[0]
		var front: Vector2i = wall + (candidate[1] as Vector2i)
		if board.tile_at(wall) == BoardDef.Tile.WALL and board.in_bounds(front) \
				and board.tile_at(front) == BoardDef.Tile.FLOOR:
			spots.append(candidate)
	return spots


func _process(delta: float) -> void:
	_time += delta
	for index: int in _flames.size():
		var phase: float = index * 2.3
		var flicker: float = 0.6 * sin(_time * 7.3 + phase) + 0.4 * sin(_time * 13.1 + phase * 1.7)
		_flames[index].scale = Vector3.ONE * (1.0 + 0.1 * flicker)
		_pools[index].albedo_color.a = POOL_COLOR.a * (0.88 + 0.12 * flicker)
		_halos[index].albedo_color.a = HALO_COLOR.a * (0.85 + 0.15 * flicker)


func _add_torch(world_of: Callable, wall: Vector2i, inward: Vector2i) -> void:
	var centre: Vector3 = world_of.call(wall)
	var step: Vector3 = (world_of.call(wall + inward) as Vector3) - centre
	var mount: Vector3 = centre + step * 0.5  # the wall's face
	var torch := TORCH.instantiate() as Node3D
	torch.name = "Torch"
	add_child(torch)
	torch.position = mount + Vector3(0.0, TORCH_HEIGHT, 0.0)
	torch.rotation.y = atan2(step.x, step.z)  # KayKit's torch sticks out along +z
	torch.scale = Vector3.ONE * TORCH_SCALE
	var halo := MeshInstance3D.new()
	var halo_quad := QuadMesh.new()
	halo_quad.size = Vector2(HALO_SIZE, HALO_SIZE)
	halo.mesh = halo_quad
	var halo_material := _glow_material(HALO_COLOR)
	halo_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.material_override = halo_material
	add_child(halo)
	halo.position = torch.position + Vector3(0.0, FLAME_HEIGHT, 0.0) + step.normalized() * 0.12
	_flames.append(halo)
	_halos.append(halo_material)
	# The pool of light on the floor in front of the wall.
	var pool := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(POOL_SIZE, POOL_SIZE)
	pool.mesh = plane
	var pool_material := _glow_material(POOL_COLOR)
	pool.material_override = pool_material
	add_child(pool)
	pool.position = Vector3(mount.x, 0.003, mount.z) + step * 0.55
	_pools.append(pool_material)


## A stone lintel with a keystone over the gateway, and the portcullis in it, set just back from
## the wall's face.
func _add_arch(board: BoardDef, world_of: Callable) -> void:
	var first: Vector2i = board.doors[0]
	var last: Vector2i = board.doors[0]
	for door: Vector2i in board.doors:
		first = door if door.x < first.x else first
		last = door if door.x > last.x else last
	var left: Vector3 = world_of.call(first)
	var right: Vector3 = world_of.call(last)
	var inward: Vector3 = (world_of.call(first + Vector2i(0, -1)) as Vector3) - left
	var middle: Vector3 = (left + right) * 0.5 + inward * GATE_INSET
	var span: float = right.x - left.x + 1.3
	var height: float = BoardView.WALL_HEIGHT
	# The lintel bridges the whole wall's depth over the opening; the keystone sits on its face.
	var gateway: Vector3 = (left + right) * 0.5
	var lintel := _mesh(_box(Vector3(span, 0.26, 1.0)), ARCH_COLOR, gateway + Vector3(0.0, height - 0.05, 0.0))
	lintel.name = "Arch"
	add_child(lintel)
	add_child(_mesh(_box(Vector3(0.34, 0.36, 0.34)), KEYSTONE, gateway + inward * 0.4 + Vector3(0.0, height + 0.02, 0.0)))
	_add_gate(middle, span - 0.5, height - 0.18)


## Iron bars with spiked feet and three cross bars, `width` wide, hanging `length` from its top
## edge at `middle` (in the lintel's plane), shut to begin with.
func _add_gate(middle: Vector3, width: float, length: float) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = IRON
	iron.metallic = 0.4
	iron.roughness = 0.6
	var pieces: Array = []
	var bars: int = int(width / BAR_SPACING) + 1
	var bar := _box(Vector3(BAR_WIDTH, length - SPIKE_LENGTH, BAR_WIDTH))
	var spike := CylinderMesh.new()
	spike.top_radius = BAR_WIDTH * 0.7
	spike.bottom_radius = 0.0
	spike.height = SPIKE_LENGTH
	spike.radial_segments = 4
	spike.rings = 1
	for index: int in bars:
		var x: float = -width * 0.5 + index * width / (bars - 1)
		pieces.append([bar, Transform3D(Basis.IDENTITY, Vector3(x, -(length - SPIKE_LENGTH) * 0.5, 0.0)), iron])
		pieces.append([spike, Transform3D(Basis.IDENTITY, Vector3(x, -length + SPIKE_LENGTH * 0.5, 0.0)), iron])
	var cross := _box(Vector3(width + BAR_WIDTH, BAR_WIDTH * 1.2, BAR_WIDTH * 1.4))
	for along: float in [0.12, 0.45, 0.78]:
		pieces.append([cross, Transform3D(Basis.IDENTITY, Vector3(0.0, -length * along, 0.0)), iron])
	_gate_width = width
	_gate = MeshInstance3D.new()
	_gate.name = "Portcullis"
	(_gate as MeshInstance3D).mesh = BoardView.merge(pieces)
	(_gate as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gate)
	_gate.position = middle + Vector3(0.0, length, 0.0)


func _glow_material(color: Color) -> StandardMaterial3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_texture = texture
	material.albedo_color = color
	return material


func _mesh(mesh: PrimitiveMesh, color: Color, at: Vector3) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
