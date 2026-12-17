extends GutTest
## BoardCamera.frame: the floor and a slice of the wall ring stay in view for any aspect ratio.

const BOARD := Vector2(9.0, 11.0)
## The floor plus WALL_SHOWN of the one-cell wall ring on each side.
const SHOWN := BOARD - Vector2.ONE * 2.0 * (1.0 - BoardCamera.WALL_SHOWN)
const CENTRE := Vector3(4.5, 0.0, 5.5)
const WALL := 1.2

var _camera: BoardCamera


func before_each() -> void:
	_camera = BoardCamera.new()
	add_child_autofree(_camera)


func test_camera_is_orthographic_keep_height_and_tilted_about_50_degrees() -> void:
	_camera.frame(CENTRE, BOARD, WALL, 16.0 / 9.0)
	assert_eq(_camera.projection, Camera3D.PROJECTION_ORTHOGONAL)
	assert_eq(_camera.keep_aspect, Camera3D.KEEP_HEIGHT)
	var forward: Vector3 = -_camera.global_transform.basis.z
	var pitch: float = rad_to_deg(asin(-forward.y))
	assert_almost_eq(pitch, BoardCamera.PITCH_DEGREES, 0.01)
	assert_almost_eq(forward.x, 0.0, 0.0001, "no yaw: the camera never rotates")


func test_wide_window_is_limited_by_height() -> void:
	_camera.frame(CENTRE, BOARD, WALL, 16.0 / 9.0)
	var pitch: float = deg_to_rad(BoardCamera.PITCH_DEGREES)
	var needed: float = SHOWN.y * sin(pitch) + WALL * cos(pitch) + BoardCamera.MARGIN
	assert_almost_eq(_camera.size, needed, 0.001)


func test_tall_narrow_window_fits_the_floor_and_a_slice_of_wall_exactly() -> void:
	var aspect: float = 390.0 / 844.0
	_camera.frame(CENTRE, BOARD, WALL, aspect)
	var visible_width: float = _camera.size * aspect
	assert_almost_eq(visible_width, SHOWN.x, 0.001)
	assert_gt(390.0 / visible_width * 1.0, 50.0, "each floor column is over 50 px on a 390 px phone")
	assert_lt(visible_width, BOARD.x, "the side walls run off the screen")


func test_the_floor_always_fits() -> void:
	for aspect: float in [0.4, 0.46, 0.75, 1.0, 1.78, 2.2]:
		_camera.frame(CENTRE, BOARD, WALL, aspect)
		assert_gte(_camera.size * aspect + 0.0001, SHOWN.x, "width at aspect %s" % aspect)


func test_degenerate_aspect_does_not_divide_by_zero() -> void:
	_camera.frame(CENTRE, BOARD, WALL, 0.0)
	assert_true(is_finite(_camera.size))
	assert_gt(_camera.size, 0.0)
