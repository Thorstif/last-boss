class_name UnitView
extends Node3D
## A unit on the board: a figure (by `kind`, the UnitDef id) with a health bar and a status label above it. It only
## draws and animates; where the unit really is lives in the BattleState. The origin sits on
## the floor under the unit. The figure itself is `body` (UnitBody), which poses in place: hops,
## lunges, squashes, topples. Presenters call it directly for those, and `bar` (HealthBar) for
## the aiming preview. Statuses and shields also show on the board itself (StatusFx).

const STEP_SECONDS: float = 0.12
const LABEL_HEIGHT: float = 1.4
const BAR_HEIGHT: float = 1.3
const DAMAGE_COLOR: Color = Color(1.0, 0.42, 0.32)
const HEAL_COLOR: Color = Color(0.45, 1.0, 0.55)
const POP_SECONDS: float = 0.8
## Floating numbers start above the health text and stack this far apart (board units).
const POP_HEIGHT: float = 1.8
const POP_STACK: float = 0.38
## Draw order of floating numbers and words: over the health bar.
const POP_PRIORITY: int = 10
const DODGE_COLOR: Color = Color(1.0, 0.86, 0.4)
const BURN_COLOR: Color = Color(1.0, 0.62, 0.2)
## The health text while a spell is aimed at the unit: what it would lose ("-5").
## The dark plate behind the health text and bar, for contrast on any floor: its colour, the
## room it leaves around them and its corner radius (label pixels, 0.01 board units each).
const PLATE_COLOR: Color = Color(0.03, 0.02, 0.07, 0.62)
const PLATE_PAD: int = 6
const PLATE_RADIUS: int = 10
const PLATE_TOP_TRIM: float = 0.45
## How far the plate sits lower than centred, so the room under the bar matches that above the text.
const PLATE_DROP: int = 5
const PREVIEW_COLOR: Color = Color(1.0, 0.5, 0.42)
## Status icons: a row just under the health bar, this wide apart (board units).
const ICON_HEIGHT: float = 1.08
const ICON_SPACING: float = 0.46
const ICON_WORLD_SIZE: float = 0.44
## Veterans' labels are gold so encounter 6 reads as different at a glance.
const VETERAN_COLOR: Color = Color(1.0, 0.82, 0.35)
## Short enough that neighbouring units' labels do not run into each other.
const STATUS_SHORT: Dictionary[StringName, String] = {&"burning": "Burn", &"chilled": "Chill", &"taunted": "Taunt",
	&"rooted": "Root", &"stunned": "Stun"}

## Plate textures by size, shared by every unit (see `_plate_texture`).
static var _plates: Dictionary[Vector2i, ImageTexture] = {}

## Which unit this draws.
var unit_id: int = -1
## The figure, posing in place.
var body: UnitBody
## The health bar, with the aiming preview.
var bar: HealthBar

var _max_hp: int = 1
var _hp: int = 1
var _statuses: Array[StringName] = []
var _shield: int = 0
var _pops_alive: int = 0
var _label: Label3D
var _plate: Sprite3D
var _status_fx: StatusFx
var _veteran: bool = false
## Status id -> icon. A status with an icon is drawn as one; the rest stay words in the label.
var _status_icons: Dictionary[StringName, Texture2D] = {}
var _icon_row: Node3D
var _tween: Tween
## How much higher than usual the bar, label and icons sit, over a tall figure.
var _lift: float = 0.0


func setup(
		id: int, color: Color, max_hp: int, veteran: bool = false,
		status_icons: Dictionary[StringName, Texture2D] = {}, kind: StringName = &"") -> void:
	unit_id = id
	add_to_group(Occluders.UNITS)  # pillars in front of it fade
	_status_icons = status_icons
	_max_hp = max_hp
	_hp = max_hp
	body = UnitBody.new()
	add_child(body)
	body.setup(color, kind)
	_lift = maxf(body.figure().top - 1.0, 0.0)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.pixel_size = 0.01
	_label.font_size = 30
	_label.outline_size = 8
	_label.render_priority = 3
	_label.outline_render_priority = 2
	_label.position.y = LABEL_HEIGHT + _lift
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM  # extra lines grow up, off the bar
	if veteran:
		_label.modulate = VETERAN_COLOR
	add_child(_label)
	_plate = Sprite3D.new()
	_plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_plate.no_depth_test = true
	_plate.shaded = false
	# Draw order: floor highlights (0), every unit's plate (1), then text and bars, so a plate
	# never covers a neighbour's text and no highlight covers a plate.
	_plate.render_priority = 1
	_plate.pixel_size = _label.pixel_size
	_plate.centered = false
	_plate.modulate = PLATE_COLOR
	add_child(_plate)
	bar = HealthBar.new()
	bar.position.y = BAR_HEIGHT + _lift
	add_child(bar)
	bar.setup(max_hp)
	bar.preview_changed.connect(_refresh_label)
	_veteran = veteran
	body.set_phase(id * 1.7)
	_status_fx = StatusFx.new()
	add_child(_status_fx)
	_icon_row = Node3D.new()
	_icon_row.position.y = ICON_HEIGHT + _lift
	add_child(_icon_row)
	_refresh_label()


## Walks through `points` (floor positions) one after another at `speed` times normal, with a
## little hop per tile, facing each step, then returns. `delay`: seconds to wait first (heroes
## filing in).
func move_along(points: Array[Vector3], speed: float = 1.0, delay: float = 0.0) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_speed_scale(speed)
	if delay > 0.0:
		_tween.tween_interval(delay)
	_tween.tween_callback(body.walk.bind(true))
	var from: Vector3 = position
	for point: Vector3 in points:
		_tween.tween_callback(body.face.bind(point - from))
		_tween.tween_callback(GameSounds.play.bind(&"step"))
		_tween.tween_method(_hop.bind(from, point), 0.0, 1.0, STEP_SECONDS)
		from = point
	_tween.tween_callback(body.walk.bind(false))
	await _tween.finished
	body.position.y = 0.0


## Slides to `point` as if shoved (fast, then easing off), and lands with a bump.
func slide_to(point: Vector3, tiles: int, speed: float = 1.0) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_speed_scale(speed)
	_tween.tween_property(self, "position", point, 0.1 + 0.07 * maxi(tiles, 1)) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	await _tween.finished
	body.squash(Vector3(1.3, 0.7, 1.3), 0.22)


func teleport_to(point: Vector3) -> void:
	if _tween != null:
		_tween.kill()
	body.walk(false)
	position = point
	body.position = Vector3.ZERO


## A quick sidestep wiggle with "Dodged!" over the head.
func dodge(speed: float = 1.0) -> void:
	pop_text("Dodged!", DODGE_COLOR, 46)
	body.sidestep(speed)


func set_hp(hp: int) -> void:
	_hp = hp
	_refresh_label()


func set_shield(value: int) -> void:
	_shield = value
	_refresh_label()


func add_status(status: StringName) -> void:
	if not _statuses.has(status):
		_statuses.append(status)
	_refresh_label()


func remove_status(status: StringName) -> void:
	_statuses.erase(status)
	_refresh_label()


## A number that pops off the unit, settles, rises and fades: "-5" for damage, "+5" for healing.
## Bigger hits pop bigger; burning ticks are orange; numbers landing together stack.
func pop_number(amount: int, heal: bool = false, burn: bool = false) -> void:
	var color: Color = HEAL_COLOR if heal else (BURN_COLOR if burn else DAMAGE_COLOR)
	pop_text(("+%d" if heal else "-%d") % amount, color, Feel.pop_size(amount))


## Text that pops off the unit like a damage number. `pace` above 1 makes it linger longer and
## drift up less; `drop` starts it that much lower (over the body), so it parts from a number
## popped with it.
func pop_text(text: String, color: Color, size: int = 44, pace: float = 1.0, drop: float = 0.0) -> void:
	var pop := Label3D.new()
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	# Above every layer of the health bar (strips 0-4, skull 5), outline included.
	pop.render_priority = POP_PRIORITY
	pop.outline_render_priority = POP_PRIORITY - 1
	pop.pixel_size = 0.01
	pop.font_size = size
	pop.outline_size = 10
	pop.text = text
	pop.modulate = color
	var base: float = POP_HEIGHT + _lift + POP_STACK * _pops_alive - drop
	pop.position = Vector3(0.12 * (_pops_alive % 2), base, 0.0)
	pop.scale = Vector3.ONE * 1.6
	_pops_alive += 1
	add_child(pop)
	var rise: Tween = create_tween().set_parallel()
	rise.tween_property(pop, "scale", Vector3.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var seconds: float = POP_SECONDS * pace
	rise.tween_property(pop, "position:y", base + 0.7 / (pace * pace), seconds).set_ease(Tween.EASE_OUT).set_delay(0.12)
	rise.tween_property(pop, "modulate:a", 0.0, seconds * 0.6).set_delay(seconds * 0.55)
	rise.chain().tween_callback(func() -> void:
		_pops_alive = maxi(_pops_alive - 1, 0)
		pop.queue_free())


## Topples over, sinks and fades over `seconds` (at once for 0); returns once gone.
func die(seconds: float = 0.0) -> void:
	body.set_charging(false)
	var overhead: Array[Node] = get_children().filter(func(child: Node) -> bool:
		return child != body and child is Node3D and (child as Node3D).visible)
	for child: Node in overhead:
		(child as Node3D).visible = false  # health and statuses go at once; the body takes its time
	if seconds > 0.0:
		await body.topple(seconds, -1.0 if unit_id % 2 == 0 else 1.0)
	visible = false
	body.rest()
	for child: Variant in overhead:
		if is_instance_valid(child):  # floating numbers free themselves meanwhile
			(child as Node3D).visible = true


## The block's world position at chest height, where bolts start and land.
func chest() -> Vector3:
	return global_position + Vector3.UP * SpellFx.FLY_HEIGHT


func _hop(t: float, from: Vector3, to: Vector3) -> void:
	position = from.lerp(to, t)
	body.hop(t)


## Replaces the statuses shown (undo, staging).
func set_statuses(statuses: Array) -> void:
	_statuses.clear()
	for status: StringName in statuses:
		_statuses.append(status)
	_refresh_label()


func shown_hp() -> int:
	return _hp


## Everything the unit shows, as text (statuses drawn as icons included), for scenarios and traces.
func label_text() -> String:
	return _compose(false)


## The statuses and shield drawn on the board right now, for traces.
func shown_effects() -> Array[String]:
	return _status_fx.shown()


## The statuses drawn as icons right now, for traces.
func shown_icons() -> Array[StringName]:
	var shown: Array[StringName] = []
	for status: StringName in _statuses:
		if _status_icons.has(status):
			shown.append(status)
	return shown


func _refresh_label() -> void:
	bar.set_values(_hp, _shield)
	body.set_low(bar.low())
	body.set_tint(StatusFx.FROST, 0.45 if _statuses.has(&"chilled") else 0.0)
	_status_fx.show_state(_statuses, _shield)
	_label.text = _compose(true)
	var loss: String = bar.preview_text().trim_suffix("KO").strip_edges()
	if loss != "":
		# The loss replaces the health line: as narrow as it, so neighbours never overlap.
		var rest: int = _label.text.find("\n")
		_label.text = loss + (_label.text.substr(rest) if rest >= 0 else "")
	_label.modulate = PREVIEW_COLOR if loss != "" else (VETERAN_COLOR if _veteran else Color.WHITE)
	_fit_plate()
	_refresh_icons()


## Sizes the plate to wrap the label's text and the bar below it.
func _fit_plate() -> void:
	var font: Font = _label.font if _label.font != null else ThemeDB.fallback_font
	var text: Vector2 = font.get_multiline_string_size(
		_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, _label.font_size)
	var unit: float = _label.pixel_size
	var bar_width: float = HealthBar.SIZE.x * HealthBar.PIXEL / unit
	var bar_bottom: float = bar.position.y - HealthBar.SIZE.y * HealthBar.PIXEL * 0.5
	# The font's line box leaves room above the digits for taller letters: trim some of it.
	var top: float = _label.position.y + (text.y - _label.font_size * PLATE_TOP_TRIM) * unit
	var size := Vector2i(ceili(maxf(text.x, bar_width)) + PLATE_PAD * 2,
		ceili((top - bar_bottom) / unit) + PLATE_PAD * 2)
	_plate.texture = _plate_texture(size)
	_plate.offset = Vector2(-size.x * 0.5, 0.0)
	_plate.position.y = bar_bottom - (PLATE_PAD + PLATE_DROP) * unit


## A white rounded rectangle of `size` pixels, made once per size and shared.
static func _plate_texture(size: Vector2i) -> ImageTexture:
	if _plates.has(size):
		return _plates[size]
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var half: Vector2 = Vector2(size) * 0.5
	var inner: Vector2 = half - Vector2.ONE * PLATE_RADIUS
	for y: int in size.y:
		for x: int in size.x:
			var q: Vector2 = (Vector2(x + 0.5, y + 0.5) - half).abs() - inner
			var edge: float = q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - PLATE_RADIUS
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(0.5 - edge, 0.0, 1.0)))
	var texture := ImageTexture.create_from_image(image)
	_plates[size] = texture
	return texture


## The label: health, then shield and statuses. `skip_iconed`: leave out statuses drawn as icons.
func _compose(skip_iconed: bool) -> String:
	var text: String = "%d/%d" % [_hp, _max_hp]
	var tags: PackedStringArray = []
	if _shield > 0:
		tags.append("Shield %d" % _shield)
	for status: StringName in _statuses:
		if skip_iconed and _status_icons.has(status):
			continue
		tags.append(STATUS_SHORT.get(status, String(status).capitalize().left(5)))
	if not tags.is_empty():
		text += "\n" + " ".join(tags)
	return text


func _refresh_icons() -> void:
	if _icon_row == null:
		return
	for child: Node in _icon_row.get_children():
		child.queue_free()
	var shown: Array[StringName] = shown_icons()
	for index: int in shown.size():
		var icon: Texture2D = _status_icons[shown[index]]
		var sprite := Sprite3D.new()
		sprite.texture = icon
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.no_depth_test = true
		sprite.render_priority = 2
		sprite.pixel_size = ICON_WORLD_SIZE / maxf(icon.get_width(), 1.0)
		sprite.position.x = (index - (shown.size() - 1) * 0.5) * ICON_SPACING
		_icon_row.add_child(sprite)
