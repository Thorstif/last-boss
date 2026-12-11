class_name BoardCamera
extends Camera3D
## Fixed orthographic camera, tilted about 50 degrees, no rotation. Orthographic keeps far
## tiles as easy to tap as near ones. `frame` keeps the whole board in view for any aspect
## ratio, so the same scene fits a phone in portrait and a desktop window.

const PITCH_DEGREES: float = 50.0
const DISTANCE: float = 30.0
## Spare world units above and below so nothing touches the screen edge.
const MARGIN: float = 0.5


## `centre`: the point to look at. `board_size`: the board in tiles. `max_height`: the tallest
## piece, which pokes up and so needs a little more vertical room. `aspect`: width / height.
## Width fits the board columns exactly: on a 390 px phone that gives 43 px per column, the
## design's tap-target floor. The side walls are allowed to fall off-screen there.
## `top_inset` and `bottom_inset` are the fractions of the screen height the HUD covers: the
## board is fitted into the band between them, so no tile sits under a button. `right_inset` is
## the fraction of the width a side column covers (landscape); the board centres in what is left.
func frame(
		centre: Vector3, board_size: Vector2, max_height: float, aspect: float,
		top_inset: float = 0.0, bottom_inset: float = 0.0, right_inset: float = 0.0) -> void:
	var pitch: float = deg_to_rad(PITCH_DEGREES)
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	# Aim at mid-height of the tall pieces: the walls' tops stick up above the ground
	# outline, so the visual middle of the content sits above the floor's middle.
	var target: Vector3 = centre + Vector3(0.0, max_height * 0.5, 0.0)
	var back := Vector3(0.0, sin(pitch), cos(pitch)) * DISTANCE
	look_at_from_position(target + back, target, Vector3.UP)
	# The ground foreshortens by sin(pitch); the tall pieces add height * cos(pitch).
	var needed_width: float = board_size.x
	var needed_height: float = board_size.y * sin(pitch) + max_height * cos(pitch) + MARGIN
	var band: float = clampf(1.0 - top_inset - bottom_inset, 0.2, 1.0)
	var width_band: float = clampf(1.0 - right_inset, 0.2, 1.0)
	size = maxf(needed_height / band, needed_width / maxf(aspect * width_band, 0.01))
	# Slide the view so the board sits in the middle of the band, not of the screen.
	position += global_basis.y * ((top_inset - bottom_inset) * 0.5 * size)
	position += global_basis.x * (right_inset * 0.5 * size * aspect)
	near = 0.05
	far = DISTANCE * 3.0
