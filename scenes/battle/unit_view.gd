class_name UnitView
extends Node3D
## A unit on the board: a placeholder block with a health bar and a status label above it. It only
## draws and animates; where the unit really is lives in the BattleState. The origin sits on
## the floor under the unit. The block itself is `body` (UnitBody), which poses in place: hops,
## lunges, squashes, topples. Presenters call it directly for those.

const STEP_SECONDS: float = 0.12
const LABEL_HEIGHT: float = 1.4
const BAR_HEIGHT: float = 1.3
## The bar texture's size in pixels; `BAR_PIXEL` turns it into board units (0.8 x 0.11).
const BAR_SIZE: Vector2i = Vector2i(100, 14)
const BAR_PIXEL: float = 0.008
const BAR_BACK: Color = Color(0.05, 0.04, 0.09, 0.9)
const BAR_FULL: Color = Color(0.35, 0.85, 0.45)
const BAR_HURT: Color = Color(1.0, 0.75, 0.25)
const BAR_LOW: Color = Color(0.95, 0.28, 0.25)
const BAR_SHIELD: Color = Color(0.45, 0.85, 1.0)
const DAMAGE_COLOR: Color = Color(1.0, 0.42, 0.32)
const HEAL_COLOR: Color = Color(0.45, 1.0, 0.55)
const POP_SECONDS: float = 0.8
## Floating numbers start above the health text and stack this far apart (board units).
const POP_HEIGHT: float = 1.8
const POP_STACK: float = 0.38
const DODGE_COLOR: Color = Color(1.0, 0.86, 0.4)
const BURN_COLOR: Color = Color(1.0, 0.62, 0.2)
## Status icons: a row just under the health bar, this wide apart (board units).
const ICON_HEIGHT: float = 1.08
const ICON_SPACING: float = 0.46
const ICON_WORLD_SIZE: float = 0.44
## Veterans' labels are gold so encounter 6 reads as different at a glance.
const VETERAN_COLOR: Color = Color(1.0, 0.82, 0.35)
## Short enough that neighbouring units' labels do not run into each other.
const STATUS_SHORT: Dictionary[StringName, String] = {&"burning": "Burn", &"chilled": "Chill", &"taunted": "Taunt",
	&"rooted": "Root", &"stunned": "Stun"}

## One white strip shared by every health bar.
static var _bar_texture: ImageTexture

## Which unit this draws.
var unit_id: int = -1
## The block, posing in place.
var body: UnitBody

var _max_hp: int = 1
var _hp: int = 1
var _statuses: Array[StringName] = []
var _shield: int = 0
var _pops_alive: int = 0
var _label: Label3D
var _bar_fill: Sprite3D
var _bar_shield: Sprite3D
## Status id -> icon. A status with an icon is drawn as one; the rest stay words in the label.
var _status_icons: Dictionary[StringName, Texture2D] = {}
var _icon_row: Node3D
var _tween: Tween


func setup(
		id: int, color: Color, max_hp: int, veteran: bool = false,
		status_icons: Dictionary[StringName, Texture2D] = {}) -> void:
	unit_id = id
	_status_icons = status_icons
	_max_hp = max_hp
	_hp = max_hp
	body = UnitBody.new()
	add_child(body)
	body.setup(color)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.pixel_size = 0.01
	_label.font_size = 30
	_label.outline_size = 8
	_label.position.y = LABEL_HEIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM  # extra lines grow up, off the bar
	if veteran:
		_label.modulate = VETERAN_COLOR
	add_child(_label)
	add_child(_bar_sprite(BAR_BACK, 0))
	_bar_fill = _bar_sprite(BAR_FULL, 1)
	add_child(_bar_fill)
	_bar_shield = _bar_sprite(BAR_SHIELD, 2)
	add_child(_bar_shield)
	_icon_row = Node3D.new()
	_icon_row.position.y = ICON_HEIGHT
	add_child(_icon_row)
	_refresh_label()


## Walks through `points` (floor positions) one after another at `speed` times normal, with a
## little hop per tile, then returns.
func move_along(points: Array[Vector3], speed: float = 1.0) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_speed_scale(speed)
	var from: Vector3 = position
	for point: Vector3 in points:
		_tween.tween_method(_hop.bind(from, point), 0.0, 1.0, STEP_SECONDS)
		from = point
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


## Text that pops off the unit like a damage number.
func pop_text(text: String, color: Color, size: int = 44) -> void:
	var pop := Label3D.new()
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	pop.render_priority = 3
	pop.pixel_size = 0.01
	pop.font_size = size
	pop.outline_size = 10
	pop.text = text
	pop.modulate = color
	var base: float = POP_HEIGHT + POP_STACK * _pops_alive
	pop.position = Vector3(0.12 * (_pops_alive % 2), base, 0.0)
	pop.scale = Vector3.ONE * 1.6
	_pops_alive += 1
	add_child(pop)
	var rise: Tween = create_tween().set_parallel()
	rise.tween_property(pop, "scale", Vector3.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	rise.tween_property(pop, "position:y", base + 0.7, POP_SECONDS).set_ease(Tween.EASE_OUT).set_delay(0.12)
	rise.tween_property(pop, "modulate:a", 0.0, POP_SECONDS * 0.6).set_delay(POP_SECONDS * 0.55)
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


## The statuses drawn as icons right now, for traces.
func shown_icons() -> Array[StringName]:
	var shown: Array[StringName] = []
	for status: StringName in _statuses:
		if _status_icons.has(status):
			shown.append(status)
	return shown


func _refresh_label() -> void:
	var ratio: float = clampf(float(_hp) / maxf(_max_hp, 1), 0.0, 1.0)
	_set_bar(_bar_fill, ratio)
	_bar_fill.modulate = BAR_FULL if ratio > 0.6 else (BAR_HURT if ratio > 0.3 else BAR_LOW)
	_set_bar(_bar_shield, clampf(float(_shield) / maxf(_max_hp, 1), 0.0, 1.0))
	_label.text = _compose(true)
	_refresh_icons()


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


## One layer of the health bar: a camera-facing strip whose left edge stays put as it shrinks.
func _bar_sprite(color: Color, priority: int) -> Sprite3D:
	if _bar_texture == null:
		var image := Image.create_empty(BAR_SIZE.x, BAR_SIZE.y, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_bar_texture = ImageTexture.create_from_image(image)
	var bar := Sprite3D.new()
	bar.texture = _bar_texture
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.no_depth_test = true
	bar.shaded = false
	bar.render_priority = priority
	bar.pixel_size = BAR_PIXEL
	bar.centered = false
	bar.offset = Vector2(-BAR_SIZE.x * 0.5, -BAR_SIZE.y * 0.5)
	bar.region_enabled = true
	bar.region_rect = Rect2(Vector2.ZERO, BAR_SIZE)
	bar.modulate = color
	bar.position.y = BAR_HEIGHT
	return bar


static func _set_bar(bar: Sprite3D, ratio: float) -> void:
	bar.visible = ratio > 0.0
	bar.region_rect = Rect2(0, 0, maxf(BAR_SIZE.x * ratio, 1.0), BAR_SIZE.y)
