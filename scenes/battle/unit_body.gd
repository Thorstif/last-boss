class_name UnitBody
extends Node3D
## A unit's figure (Figure) and how it moves in place: it hangs off this node, which sits at the
## unit's feet, so squashes, hops, lunges and falls all pivot from the floor. It never changes
## where the unit is (UnitView's position); every pose ends back at rest. Underneath the poses the
## figure never quite stands still: it plays its idle animation, the boss hovers, and a unit low
## on health flickers red. The hover moves only the figure inside this node, so poses never fight
## it. Poses also cue the figure's own animations: casting before acting, flinching when hit,
## falling when it dies. A soft shadow stays on the floor under it through hops and hovering.
## The figure turns (`face`) toward wherever the unit last acted or stepped, and keeps facing
## there; turning is the figure's alone, so it never fights a pose either.

## The body has hit the floor while dying, at `where` (on the floor, where it lies).
signal fell(where: Vector3)

## Height of the figures (heroes; the boss's hat pokes a little higher).
const HEIGHT: float = 1.0
## How long a turn to face somewhere takes.
const TURN_SECONDS: float = 0.12
const HOP_HEIGHT: float = 0.14
## How far a lunge reaches toward its target (board units).
const LUNGE_REACH: float = 0.38
## How far a slammed unit jolts into what stopped it.
const SLAM_JOLT: float = 0.3
const CHARGE_COLOR: Color = Color(1.0, 0.4, 0.25)
const LOW_COLOR: Color = Color(1.0, 0.1, 0.05)
## The selection glow (the design's cool white-blue): how bright it pulses on the figure, and
## the ring on the floor around it (wider than a wind-up's ring, so both show at once).
const SELECT_COLOR: Color = Color(0.55, 0.85, 1.0)
const SELECT_GLOW: float = 0.3
const SELECT_PULSE: float = 0.15
const SELECT_RING: float = 0.56
## Idle motion: how high the boss hovers.
const HOVER: float = 0.07
const HOVER_BOB: float = 0.05

## Hovers above the floor (the boss).
var floating: bool = false
## The player has tapped this unit to look at it: it glows a soft, pulsing blue, with a blue ring
## on the floor around it.
var selected: bool = false:
	set(value):
		selected = value
		if _ring != null:
			_ring.visible = value
		if _figure != null and not value:
			_figure.select(0.0)

## How far toward white the figure is flashed (hits, gathering itself), 0 to 1.
var flash: float = 0.0:
	set(value):
		flash = value
		_repaint()
## The figure's opacity (fades out as it dies).
var fade: float = 1.0:
	set(value):
		fade = value
		_repaint()

var _figure: Figure
var _shadow: MeshInstance3D
var _shadow_material: StandardMaterial3D
var _tint: Color = Color.WHITE
var _tint_amount: float = 0.0
## The pose animation (squash, lunge, rise): one at a time, the newest wins.
var _pose: Tween
var _turn: Tween
var _aura: MeshInstance3D
var _aura_material: StandardMaterial3D
var _ring: MeshInstance3D
var _charge_time: float = 0.0
var _idle_time: float = 0.0
var _low: bool = false
## Lying down after dying (until `rest`).
var _fallen: bool = false


## `kind` picks the figure (`UnitDef.id`); `color` is the unit's team colour.
func setup(color: Color, kind: StringName = &"") -> void:
	_shadow = _make_shadow()
	add_child(_shadow)
	_figure = Figure.build(kind, color)
	add_child(_figure)
	_aura = _make_ring(CHARGE_COLOR)
	_aura_material = _aura.material_override as StandardMaterial3D
	add_child(_aura)
	_ring = _make_ring(Color(SELECT_COLOR, 0.8))
	_ring.scale = Vector3(SELECT_RING, 0.1, SELECT_RING)
	add_child(_ring)


## Turns the figure to face along `direction` (a world direction; its height is ignored) over
## `seconds`, the short way round. A direction of nothing leaves it as it is.
func face(direction: Vector3, seconds: float = TURN_SECONDS) -> void:
	if Vector2(direction.x, direction.z).length() < 0.01:
		return
	var current: float = _figure.rotation.y
	var target: float = current + wrapf(atan2(direction.x, direction.z) - current, -PI, PI)
	if _turn != null:
		_turn.kill()
	if seconds <= 0.0:
		_figure.rotation.y = target
		return
	_turn = create_tween()
	_turn.tween_property(_figure, "rotation:y", target, seconds).set_ease(Tween.EASE_OUT)


## Which way the figure faces: its turn about the vertical, in radians (0 faces +z).
func facing() -> float:
	return wrapf(_figure.rotation.y, -PI, PI)


## Walks on the spot while UnitView moves it from tile to tile, or stops.
func walk(on: bool) -> void:
	_figure.walk(on)


## A different starting point for each unit's idle motion, so they do not move in step.
func set_phase(phase: float) -> void:
	_idle_time = phase


## Tints the figure toward `tint` by `amount` (0 for its own colours): Chilled turns it icy.
func set_tint(tint: Color, amount: float) -> void:
	_tint = tint
	_tint_amount = amount
	_repaint()


## Low on health: the figure pulses red until healed.
func set_low(on: bool) -> void:
	_low = on
	if not on:
		_figure.warn(0.0)


## The figure's parts, for tests.
func figure() -> Figure:
	return _figure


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
	_fallen = false
	_figure.idle()
	_figure.set_transparent(false)
	flash = 0.0
	fade = 1.0


## Lands or is slammed: squashes to `pose` and springs back over `seconds`.
func squash(pose: Vector3, seconds: float) -> void:
	_new_pose(1.0)
	scale = pose
	_pose.tween_property(self, "scale", Vector3.ONE, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## Gathers itself before acting: rises a little and brightens. Returns once wound up; it
## settles back on its own.
func anticipate(speed: float = 1.0) -> void:
	_figure.act(&"cast", 1.6 * speed)
	_new_pose(speed)
	_pose.tween_property(self, "position:y", 0.16, 0.12).set_ease(Tween.EASE_OUT)
	_pose.parallel().tween_property(self, "flash", 0.45, 0.12)
	await _pose.finished
	_new_pose(speed)
	_pose.tween_property(self, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN)
	_pose.parallel().tween_property(self, "flash", 0.0, 0.2)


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
## Given `thrown` (a world direction), it was slammed that way into a wall or unit: it jolts into
## it, flattened against it, before springing back.
func impact(hold: float = 0.0, speed: float = 1.0, thrown: Vector3 = Vector3.ZERO) -> void:
	_new_pose(speed)
	_figure.act(&"hit", speed)
	flash = 1.0
	thrown.y = 0.0
	if thrown.length() > 0.01:
		_pose.tween_property(self, "position", thrown.normalized() * SLAM_JOLT, 0.05).set_ease(Tween.EASE_IN)
		_pose.parallel().tween_property(self, "scale", Vector3(0.75, 1.15, 0.75), 0.05)
		_pose.tween_interval(0.06)
		_pose.tween_property(self, "position", Vector3.ZERO, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	else:
		scale = Vector3(1.22, 0.78, 1.22)
	if hold > 0.0:
		_pose.tween_interval(hold)
	_pose.tween_property(self, "flash", 0.0, 0.14)
	_pose.parallel().tween_property(self, "scale", Vector3.ONE, 0.2) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## A quick sidestep wiggle.
func sidestep(speed: float = 1.0) -> void:
	_new_pose(speed)
	_pose.tween_property(self, "position:x", 0.28, 0.08).set_ease(Tween.EASE_OUT)
	_pose.tween_property(self, "position:x", -0.12, 0.1)
	_pose.tween_property(self, "position:x", 0.0, 0.12)


## Falls down dead (its death animation, turned a little toward `side`, 1 or -1), then sinks and
## fades, all over `seconds`; returns once gone.
func topple(seconds: float, side: float) -> void:
	_new_pose(1.0)
	_fallen = true
	_figure.set_transparent(true)
	_figure.act(&"die", _figure.length(&"die") / maxf(seconds * 0.55, 0.05))
	_pose.tween_property(self, "rotation:y", side * deg_to_rad(25.0), seconds * 0.55) \
		.set_ease(Tween.EASE_OUT)
	_pose.tween_callback(func() -> void: fell.emit(_figure.lying_point()))
	_pose.tween_property(self, "position:y", -0.35, seconds * 0.45)
	_pose.parallel().tween_property(self, "fade", 0.0, seconds * 0.45)
	await _pose.finished


## A wind-up is charging: a pulsing ring at the unit's feet until it resolves or is cancelled.
func set_charging(on: bool) -> void:
	_aura.visible = on
	_charge_time = 0.0


func charging() -> bool:
	return _aura.visible


func _process(delta: float) -> void:
	_idle_time += delta
	_figure.position = _figure.stand
	if floating:
		_figure.position.y += HOVER + HOVER_BOB * sin(_idle_time * 2.1)
	# The shadow stays on the floor and shrinks the higher the figure rises.
	var lift: float = maxf(position.y + _figure.position.y, 0.0)
	_shadow.position = Vector3(_figure.stand.x, 0.004 - position.y, _figure.stand.z)
	_shadow.scale = Vector3.ONE * clampf(1.0 - lift * 0.9, 0.55, 1.0)
	_shadow.visible = not _fallen
	if _low:
		_figure.warn(0.55 * (0.5 + 0.5 * sin(_idle_time * TAU * 1.3)))
	if selected:
		_figure.select(SELECT_GLOW + SELECT_PULSE * sin(_idle_time * TAU * 0.9))
	_ring.visible = selected and not _fallen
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


func _repaint() -> void:
	if _figure != null:
		_figure.paint(_tint, _tint_amount, flash, fade)
	if _shadow_material != null:
		_shadow_material.albedo_color.a = fade


## A soft dark disc on the floor, fading out to its rim.
func _make_shadow() -> MeshInstance3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.55))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	_shadow_material = StandardMaterial3D.new()
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.albedo_texture = texture
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.86, 0.86)
	quad.material = _shadow_material
	var shadow := MeshInstance3D.new()
	shadow.mesh = quad
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shadow


## A flat ring on the floor at the unit's feet, in `color` (hidden until wanted).
func _make_ring(color: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.8
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 6
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = material
	ring.position.y = 0.06
	ring.scale = Vector3(0.45, 0.1, 0.45)
	ring.visible = false
	return ring
