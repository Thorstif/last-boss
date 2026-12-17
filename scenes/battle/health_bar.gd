class_name HealthBar
extends Node3D

## The aiming preview started, changed or ended: the unit's health text should follow.
signal preview_changed
## The health bar over a unit: a dark back, a pale trail that drains down a moment after a hit
## (so a big hit reads as big), the coloured fill, the shield on top, and while a spell is aimed
## at the unit, a blinking chunk for the health it would lose and a skull above it when it would
## die. The unit's own health text shows the loss ("-5"; `preview_changed` tells it).
## Camera-facing strips, rounded at both ends, whose left edges stay put as they shrink.

## The bar texture's size in pixels; `PIXEL` turns it into board units (0.8 x 0.11).
const SIZE: Vector2i = Vector2i(100, 14)
const PIXEL: float = 0.008
const BACK: Color = Color(0.05, 0.04, 0.09, 0.9)
const FULL: Color = Color(0.35, 0.85, 0.45)
const HURT: Color = Color(1.0, 0.75, 0.25)
const LOW: Color = Color(0.95, 0.28, 0.25)
const SHIELD: Color = Color(0.45, 0.85, 1.0)
const TRAIL: Color = Color(1.0, 0.93, 0.82)
const PREVIEW: Color = Color(1.0, 0.25, 0.2)
## The trail waits this long after a hit, then drains over `TRAIL_SECONDS`.
const TRAIL_DELAY: float = 0.28
const TRAIL_SECONDS: float = 0.35
## Health at or under this fraction shows red (and the body flickers).
const LOW_RATIO: float = 0.3
const SKULL: Texture2D = preload("res://art/icons/lethal.svg")
## How far above the bar the skull sits: over the unit's health text.
const SKULL_RISE: float = 0.95
## Draw order of the back strip; the others stack above it. Above the floor's highlights (0) and
## the unit's backplate (1), see `UnitView`.
const PRIORITY: int = 2

## White pill textures shared by every bar, one per width and end shape (see `_pill`).
static var _pills: Dictionary[Vector3i, ImageTexture] = {}

var _max_hp: int = 1
var _hp: int = 1
var _shield: int = 0
## Where the trail stands, as a fraction of the bar.
var _trail_ratio: float = 1.0
var _fill: Sprite3D
var _trail: Sprite3D
var _shield_strip: Sprite3D
var _chunk: Sprite3D
## The previewed hit: health lost, shield lost, and whether it kills. -1 damage: no preview.
var _preview_damage: int = -1
var _preview_shield: int = 0
var _skull: Sprite3D
var _drain: Tween
var _blink_time: float = 0.0


func setup(max_hp: int) -> void:
	_max_hp = maxi(max_hp, 1)
	_hp = max_hp
	add_child(_strip(BACK, PRIORITY))
	_trail = _strip(TRAIL, PRIORITY + 1)
	add_child(_trail)
	_fill = _strip(FULL, PRIORITY + 2)
	add_child(_fill)
	_shield_strip = _strip(SHIELD, PRIORITY + 3)
	add_child(_shield_strip)
	_chunk = _strip(PREVIEW, PRIORITY + 4)
	add_child(_chunk)
	_skull = Sprite3D.new()
	_skull.texture = SKULL
	_skull.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_skull.no_depth_test = true
	_skull.render_priority = PRIORITY + 5
	_skull.pixel_size = 0.4 / maxf(SKULL.get_width(), 1.0)
	_skull.position = Vector3(0.0, SKULL_RISE, 0.0)
	add_child(_skull)
	clear_preview()
	_refresh()


## New health and shield. A drop leaves the trail behind to drain; a gain fills at once.
func set_values(hp: int, shield: int) -> void:
	var dropped: bool = hp < _hp
	_hp = hp
	_shield = shield
	var ratio: float = _ratio(hp)
	if dropped and is_inside_tree():
		if _drain != null:
			_drain.kill()
		_drain = create_tween()
		_drain.tween_interval(TRAIL_DELAY)
		_drain.tween_method(_set_trail, _trail_ratio, ratio, TRAIL_SECONDS) \
			.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	else:
		if _drain != null:
			_drain.kill()
		_set_trail(maxf(ratio, 0.0) if not dropped else ratio)
	_refresh()


## Shows what an aimed spell would do: the health it would take blinks, the number shows beside
## the bar, and a skull if it would kill.
func preview(damage: int, shield_loss: int, lethal: bool) -> void:
	var after: int = maxi(_hp - damage, 0)
	_place_chunk(_ratio(after), _ratio(_hp))
	_chunk.visible = damage > 0
	_skull.visible = lethal
	_preview_damage = damage
	_preview_shield = shield_loss
	_blink_time = 0.0
	set_process(_chunk.visible or _skull.visible)
	preview_changed.emit()


func clear_preview() -> void:
	var had: bool = _preview_damage >= 0
	_chunk.visible = false
	_skull.visible = false
	_preview_damage = -1
	_preview_shield = 0
	set_process(false)
	if had:
		preview_changed.emit()


## What the preview shows, for traces: "-7", "-7 (-3) KO" (shield lost in brackets), or "".
func preview_text() -> String:
	if _preview_damage < 0:
		return ""
	var parts: PackedStringArray = []
	if _preview_damage > 0:
		parts.append("-%d" % _preview_damage)
	if _preview_shield > 0:
		parts.append("(-%d)" % _preview_shield)
	if _skull.visible:
		parts.append("KO")
	return " ".join(parts)


## How far the trail still is above the fill (0 once it has caught up), for tests.
func trail_gap() -> float:
	return maxf(_trail_ratio - _ratio(_hp), 0.0)


func low() -> bool:
	return _hp > 0 and _ratio(_hp) <= LOW_RATIO


func _process(delta: float) -> void:
	_blink_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_blink_time * TAU * 2.2)
	_chunk.modulate = PREVIEW.lerp(Color.WHITE, 0.6 * pulse)
	_skull.modulate.a = 0.65 + 0.35 * pulse


func _refresh() -> void:
	var ratio: float = _ratio(_hp)
	_set_width(_fill, ratio)
	_fill.modulate = FULL if ratio > 0.6 else (HURT if ratio > LOW_RATIO else LOW)
	_set_width(_shield_strip, _ratio(_shield))
	if _trail_ratio < ratio:
		_set_trail(ratio)


func _set_trail(ratio: float) -> void:
	_trail_ratio = ratio
	_set_width(_trail, ratio)


func _ratio(value: int) -> float:
	return clampf(float(value) / _max_hp, 0.0, 1.0)


## The preview chunk covers the bar from `from` to `to` (fractions). Its right end is the fill's
## rounded end; its left end is square unless it starts at the bar's own start.
func _place_chunk(from: float, to: float) -> void:
	var start: float = SIZE.x * from
	var width: float = maxf(SIZE.x * (to - from), 1.0)
	_chunk.offset = Vector2(-SIZE.x * 0.5 + start, -SIZE.y * 0.5)
	_chunk.texture = _pill(width, from <= 0.0, true)
	_chunk.region_rect = Rect2(0, 0, width, SIZE.y)


func _strip(color: Color, priority: int) -> Sprite3D:
	var strip := Sprite3D.new()
	strip.texture = _pill(SIZE.x, true, true)
	strip.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	strip.no_depth_test = true
	strip.shaded = false
	strip.render_priority = priority
	strip.pixel_size = PIXEL
	strip.centered = false
	strip.offset = Vector2(-SIZE.x * 0.5, -SIZE.y * 0.5)
	strip.region_enabled = true
	strip.region_rect = Rect2(Vector2.ZERO, SIZE)
	strip.modulate = color
	return strip


static func _set_width(strip: Sprite3D, ratio: float) -> void:
	strip.visible = ratio > 0.0
	var width: float = maxf(SIZE.x * ratio, 1.0)
	strip.texture = _pill(width, true, true)
	strip.region_rect = Rect2(0, 0, width, SIZE.y)


## A white bar `width` pixels long and `SIZE.y` high with half-round ends where asked, its edges
## softened a pixel. Made once per width and kept: a draining trail reuses them.
static func _pill(width: float, round_left: bool, round_right: bool) -> ImageTexture:
	var w: int = maxi(roundi(width), 1)
	var key := Vector3i(w, int(round_left), int(round_right))
	if _pills.has(key):
		return _pills[key]
	var h: int = SIZE.y
	var radius: float = minf(h * 0.5, w * 0.5)
	var image := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var px: float = x + 0.5
			var centre_x: float = px
			if round_left:
				centre_x = maxf(centre_x, radius)
			if round_right:
				centre_x = minf(centre_x, w - radius)
			var edge: float = Vector2(px - centre_x, y + 0.5 - h * 0.5).length() - radius
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(0.5 - edge, 0.0, 1.0)))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_pills[key] = texture
	return texture
