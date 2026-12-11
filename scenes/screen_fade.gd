class_name ScreenFade
extends CanvasLayer
## Screen changes (title to fight, fight to fight) come up out of black instead of cutting. The
## new screen is already there underneath and takes taps at once; the black only fades away.

const SECONDS: float = 0.35
const COLOR: Color = Color(0.03, 0.02, 0.06)

var _cover: ColorRect
var _tween: Tween


func _init() -> void:
	layer = 100
	_cover = ColorRect.new()
	_cover.color = COLOR
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.visible = false
	add_child(_cover)


## Covers the screen at once and fades the cover away.
func reveal(seconds: float = SECONDS) -> void:
	if _tween != null:
		_tween.kill()
	_cover.visible = true
	_cover.modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_property(_cover, "modulate:a", 0.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.tween_callback(func() -> void: _cover.visible = false)


func fading() -> bool:
	return _cover.visible
