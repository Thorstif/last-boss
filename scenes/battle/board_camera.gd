class_name BoardCamera
extends Camera3D
## Fixed orthographic camera, tilted about 50 degrees, no rotation. Orthographic keeps far
## tiles as easy to tap as near ones. `frame` keeps the whole board in view for any aspect
## ratio, so the same scene fits a phone in portrait and a desktop window.

const PITCH_DEGREES: float = 50.0
const DISTANCE: float = 30.0
## Spare world units above and below: a sliver, so the walls never touch the HUD or the edge.
const MARGIN: float = 0.2
## How much of the wall ring's depth stays in view on each side (0 to 1): the floor fills the
## screen and the walls run off its edges.
const WALL_SHOWN: float = 0.2
## Shake: the furthest the view jolts at full strength (world units), and how fast it calms.
const SHAKE_REACH: float = 0.22
const SHAKE_DECAY: float = 2.6

## Screen shake on or off (the player's setting).
var shake_enabled: bool = true

var _trauma: float = 0.0
var _time: float = 0.0
var _push: Tween


## Jolts the view; `strength` 0 to 1 adds up, so hits in a row shake harder. Only the lens
## moves (h_offset / v_offset), never the framing.
func shake(strength: float) -> void:
	if not shake_enabled:
		return
	_trauma = clampf(_trauma + strength, 0.0, 1.0)
	set_process(true)


## Pushes in on `point` (a world position): the view slides part of the way toward it and zooms
## by `zoom` (0.8 = 20% closer) over `seconds`. The next `frame` puts it back.
func push_in(point: Vector3, zoom: float = 0.82, seconds: float = 0.5) -> void:
	var toward: Vector3 = point - _look_point()
	if _push != null:
		_push.kill()
	_push = create_tween().set_parallel()
	_push.tween_property(self, "size", size * zoom, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_push.tween_property(self, "position", position + toward * 0.35, seconds) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## How shaken the view is right now (0 when still), for traces.
func shaking() -> float:
	return _trauma


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	_trauma = maxf(_trauma - SHAKE_DECAY * delta, 0.0)
	var amount: float = _trauma * _trauma * SHAKE_REACH
	h_offset = amount * sin(_time * 53.0)
	v_offset = amount * cos(_time * 47.0 + 1.3)
	if _trauma <= 0.0:
		h_offset = 0.0
		v_offset = 0.0
		set_process(false)


## `centre`: the point to look at. `board_size`: the board in tiles, walls included. `max_height`:
## the tallest piece, which pokes up and so needs a little more vertical room. `aspect`: width /
## height. The view fits the floor plus `WALL_SHOWN` of the wall ring on each side: on a 390 px
## phone the 7 floor columns get about 53 px each (the design's tap-target floor is 43).
## `top_inset` and `bottom_inset` are the fractions of the screen height the HUD covers: the
## board is fitted into the band between them, so no tile sits under a button. `right_inset` is
## the fraction of the width a side column covers (landscape); the board centres in what is left.
func frame(
		centre: Vector3, board_size: Vector2, max_height: float, aspect: float,
		top_inset: float = 0.0, bottom_inset: float = 0.0, right_inset: float = 0.0) -> void:
	if _push != null:
		_push.kill()
	var pitch: float = deg_to_rad(PITCH_DEGREES)
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	# Aim at mid-height of the tall pieces: the walls' tops stick up above the ground
	# outline, so the visual middle of the content sits above the floor's middle.
	var target: Vector3 = centre + Vector3(0.0, max_height * 0.5, 0.0)
	var back := Vector3(0.0, sin(pitch), cos(pitch)) * DISTANCE
	look_at_from_position(target + back, target, Vector3.UP)
	# The ground foreshortens by sin(pitch); the tall pieces add height * cos(pitch).
	var shown: Vector2 = board_size - Vector2.ONE * 2.0 * (1.0 - WALL_SHOWN)
	var needed_width: float = shown.x
	var needed_height: float = shown.y * sin(pitch) + max_height * cos(pitch) + MARGIN
	var band: float = clampf(1.0 - top_inset - bottom_inset, 0.2, 1.0)
	var width_band: float = clampf(1.0 - right_inset, 0.2, 1.0)
	size = maxf(needed_height / band, needed_width / maxf(aspect * width_band, 0.01))
	# Slide the view so the board sits in the middle of the band, not of the screen.
	position += global_basis.y * ((top_inset - bottom_inset) * 0.5 * size)
	position += global_basis.x * (right_inset * 0.5 * size * aspect)
	near = 0.05
	far = DISTANCE * 3.0


## Where the view's centre line meets the floor.
func _look_point() -> Vector3:
	var forward: Vector3 = -global_basis.z
	if absf(forward.y) < 0.001:
		return global_position
	return global_position + forward * (-global_position.y / forward.y)
