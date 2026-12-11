class_name UnitBody
extends Node3D
## A unit's placeholder block and how it moves in place: it hangs off this node, which sits at the
## unit's feet, so squashes, hops, lunges and topples all pivot from the floor. It never changes
## where the unit is (UnitView's position); every pose ends back at rest. Underneath the poses the
## block never quite stands still: heroes breathe, the boss hovers, and a unit low on health
## flickers red. That idle motion moves only the block inside this node, so poses never fight it.

const SIZE: Vector3 = Vector3(0.6, 1.0, 0.6)
const HOP_HEIGHT: float = 0.14
## How far a lunge reaches toward its target (board units).
const LUNGE_REACH: float = 0.38
const CHARGE_COLOR: Color = Color(1.0, 0.4, 0.25)
const LOW_COLOR: Color = Color(1.0, 0.1, 0.05)
## Idle motion: how much heroes breathe (fraction of height) and how high the boss hovers.
const BREATH: float = 0.03
const HOVER: float = 0.07
const HOVER_BOB: float = 0.05

## Hovers instead of breathing (the boss).
var floating: bool = false

var _block: MeshInstance3D
var _material: StandardMaterial3D
var _color: Color = Color.WHITE
## The pose animation (squash, lunge, rise): one at a time, the newest wins.
var _pose: Tween
var _aura: MeshInstance3D
var _aura_material: StandardMaterial3D
var _charge_time: float = 0.0
var _idle_time: float = 0.0
var _low: bool = false
## The colour it rests at: its own, or tinted by a status (Chilled).
var _base: Color = Color.WHITE


func setup(color: Color) -> void:
	_color = color
	_base = color
	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = SIZE
	_block = MeshInstance3D.new()
	_block.mesh = mesh
	_block.material_override = _material
	_block.position.y = SIZE.y * 0.5
	add_child(_block)
	_aura = _make_aura()
	add_child(_aura)


## A different starting point for each unit's idle motion, so they do not move in step.
func set_phase(phase: float) -> void:
	_idle_time = phase


## Tints the block toward `tint` by `amount` (0 for its own colour): Chilled turns it icy.
func set_tint(tint: Color, amount: float) -> void:
	_color = _base.lerp(tint, amount)
	if _pose == null or not _pose.is_running():
		_material.albedo_color = Color(_color, _material.albedo_color.a)


## Low on health: the block pulses red until healed.
func set_low(on: bool) -> void:
	_low = on
	_material.emission_enabled = on
	if on:
		_material.emission = LOW_COLOR
		_material.emission_energy_multiplier = 0.0


## Height of a hop `t` of the way (0 to 1) through a step.
func hop(t: float) -> void:
	position.y = HOP_HEIGHT * sin(PI * t)


## Back to rest at once: no offset, upright, full size, its own colour.
func rest() -> void:
	if _pose != null:
		_pose.kill()
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	scale = Vector3.ONE
	_material.albedo_color = _color
	_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED


## Lands or is slammed: squashes to `pose` and springs back over `seconds`.
func squash(pose: Vector3, seconds: float) -> void:
	_new_pose(1.0)
	scale = pose
	_pose.tween_property(self, "scale", Vector3.ONE, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## Gathers itself before acting: rises a little and brightens. Returns once wound up; it
## settles back on its own.
func anticipate(speed: float = 1.0) -> void:
	_new_pose(speed)
	_pose.tween_property(self, "position:y", 0.16, 0.12).set_ease(Tween.EASE_OUT)
	_pose.parallel().tween_property(_material, "albedo_color", _color.lerp(Color.WHITE, 0.45), 0.12)
	await _pose.finished
	_new_pose(speed)
	_pose.tween_property(self, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN)
	_pose.parallel().tween_property(_material, "albedo_color", _color, 0.2)


## Lunges toward `target` (a world position); returns at the moment of contact, then steps back.
func lunge(target: Vector3, speed: float = 1.0) -> void:
	var toward: Vector3 = target - global_position
	toward.y = 0.0
	var reach: Vector3 = toward.normalized() * LUNGE_REACH if toward.length() > 0.01 else Vector3.ZERO
	_new_pose(speed)
	_pose.tween_property(self, "position", reach, 0.07).set_ease(Tween.EASE_IN)
	await _pose.finished
	_new_pose(speed)
	_pose.tween_property(self, "position", Vector3.ZERO, 0.16).set_ease(Tween.EASE_OUT)


## Blinks out (shrinks to a sliver) and returns once gone.
func vanish(speed: float = 1.0) -> void:
	_new_pose(speed)
	_pose.tween_property(self, "scale", Vector3(0.05, 1.5, 0.05), 0.12).set_ease(Tween.EASE_IN)
	await _pose.finished


## Blinks back in after `vanish`.
func appear(speed: float = 1.0) -> void:
	_new_pose(speed)
	_pose.tween_property(self, "scale", Vector3.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	await _pose.finished


## Struck: flashes white and squashes, holds for `hold` seconds (hit-stop), then springs back.
func impact(hold: float = 0.0, speed: float = 1.0) -> void:
	_new_pose(speed)
	_material.albedo_color = Color.WHITE
	scale = Vector3(1.22, 0.78, 1.22)
	if hold > 0.0:
		_pose.tween_interval(hold)
	_pose.tween_property(_material, "albedo_color", _color, 0.14)
	_pose.parallel().tween_property(self, "scale", Vector3.ONE, 0.2) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## A quick sidestep wiggle.
func sidestep(speed: float = 1.0) -> void:
	_new_pose(speed)
	_pose.tween_property(self, "position:x", 0.28, 0.08).set_ease(Tween.EASE_OUT)
	_pose.tween_property(self, "position:x", -0.12, 0.1)
	_pose.tween_property(self, "position:x", 0.0, 0.12)


## Topples over from its feet, sinks and fades over `seconds`; returns once gone. `side` is the
## direction it falls (1 or -1).
func topple(seconds: float, side: float) -> void:
	_new_pose(1.0)
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pose.tween_property(self, "rotation:z", side * deg_to_rad(88.0), seconds * 0.55) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_pose.tween_property(self, "position:y", -0.35, seconds * 0.45)
	_pose.parallel().tween_property(_material, "albedo_color:a", 0.0, seconds * 0.45)
	await _pose.finished


## A wind-up is charging: a pulsing ring at the unit's feet until it resolves or is cancelled.
func set_charging(on: bool) -> void:
	_aura.visible = on
	_charge_time = 0.0


func charging() -> bool:
	return _aura.visible


func _process(delta: float) -> void:
	_idle_time += delta
	if floating:
		_block.scale = Vector3.ONE
		_block.position.y = SIZE.y * 0.5 + HOVER + HOVER_BOB * sin(_idle_time * 2.1)
	else:
		var breath: float = 1.0 + BREATH * sin(_idle_time * 2.6)
		_block.scale = Vector3(1.0, breath, 1.0)
		_block.position.y = SIZE.y * 0.5 * breath  # the feet stay on the floor
	if _low:
		_material.emission_energy_multiplier = 0.55 * (0.5 + 0.5 * sin(_idle_time * TAU * 1.3))
	if _aura.visible:
		_charge_time += delta
		var pulse: float = 0.5 + 0.5 * sin(_charge_time * TAU * 1.4)
		var size: float = 0.42 + 0.08 * pulse
		_aura.scale = Vector3(size, 0.1, size)
		_aura_material.albedo_color.a = 0.45 + 0.45 * pulse


func _new_pose(speed: float) -> void:
	if _pose != null:
		_pose.kill()
	_pose = create_tween()
	_pose.set_speed_scale(speed)


func _make_aura() -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.8
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 6
	_aura_material = StandardMaterial3D.new()
	_aura_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_material.albedo_color = CHARGE_COLOR
	var aura := MeshInstance3D.new()
	aura.mesh = torus
	aura.material_override = _aura_material
	aura.position.y = 0.06
	aura.scale = Vector3(0.45, 0.1, 0.45)
	aura.visible = false
	return aura
