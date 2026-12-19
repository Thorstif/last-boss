class_name ButtonFx
extends RefCounted
## How buttons feel: every button squashes a little while pressed and springs back; a refused
## press wiggles; a changed spell flashes gold. Also dresses buttons with their icons. Scale and
## modulate only, so containers never fight it.

## Buttons with this meta animate themselves (the upgrade cards) and are left alone.
const OWN_MOTION: StringName = &"own_motion"
const HAS_FEEL: StringName = &"press_feel"
const WIGGLE_HOME: StringName = &"wiggle_home"
const PRESSED_SCALE: float = 0.94
const FLASH_COLOR: Color = Color(1.0, 0.85, 0.4)
## A button with its icon beside its text, and the text and width it was last centred for.
const BESIDE: StringName = &"icon_beside"
const BESIDE_ICON: StringName = &"icon_beside_icon"
## The least space kept either side of a `beside` button's content.
const BESIDE_PAD: float = 10.0
const BUTTON_STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]


## Gives every button under `root`, now and added later, the press squash.
static func watch(root: Node) -> void:
	for button: Node in root.find_children("*", "BaseButton", true, false):
		press_feel(button as BaseButton)
	var tree: SceneTree = root.get_tree()
	if tree != null and not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)


static func press_feel(button: BaseButton) -> void:
	if button.has_meta(OWN_MOTION) or button.has_meta(HAS_FEEL):
		return
	button.set_meta(HAS_FEEL, true)
	button.button_down.connect(_squash.bind(button))
	button.button_up.connect(_spring.bind(button))


## A refused press: a quick side-to-side wiggle.
static func wiggle(control: Control) -> void:
	# A wiggle started mid-wiggle starts from where the first began, so it never drifts.
	GameSounds.play(&"deny")
	var start: float = control.get_meta(WIGGLE_HOME, control.position.x)
	control.set_meta(WIGGLE_HOME, start)
	var tween: Tween = control.create_tween()
	for offset: float in [-10.0, 9.0, -6.0, 3.0]:
		tween.tween_property(control, "position:x", start + offset, 0.04)
	tween.tween_property(control, "position:x", start, 0.05)
	tween.tween_callback(control.remove_meta.bind(WIGGLE_HOME))


## Draws the eye: the control flashes gold `times` times.
static func flash(control: Control, times: int = 3) -> void:
	var tween: Tween = control.create_tween()
	for step: int in times:
		tween.tween_property(control, "modulate", FLASH_COLOR * 1.4, 0.16)
		tween.tween_property(control, "modulate", Color.WHITE, 0.22)


## Puts an icon on a button, above its text, or `beside` it on one line (saves height). No icon:
## the button stays text-only.
static func dress(button: Button, icon: Texture2D, icon_size: int = 44, beside: bool = false) -> void:
	if icon == null:
		return
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if beside else HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if beside else VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", icon_size)
	if beside:
		button.set_meta(BESIDE, "")
		button.set_meta(BESIDE_ICON, icon)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.resized.connect(centre_beside.bind(button))
		centre_beside(button)


## Centres a `beside` button's icon and text together. Godot draws a left icon at the button's
## left edge, so the content is left-aligned and padded by half the spare width. Where icon and
## text do not both fit (a narrow side column), the icon goes and the text stays. Call again when
## its text changes; it does nothing if neither text nor width has.
static func centre_beside(button: Button) -> void:
	if not button.has_meta(BESIDE):
		return
	var key: String = "%s|%d" % [button.text, roundi(button.size.x)]
	if button.get_meta(BESIDE) == key:
		return
	button.set_meta(BESIDE, key)
	var font: Font = button.get_theme_font(&"font")
	var text_width: float = font.get_string_size(
		button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x
	var content: float = button.get_theme_constant(&"icon_max_width") \
		+ button.get_theme_constant(&"h_separation") + text_width
	var fits: bool = content + 2.0 * BESIDE_PAD <= button.size.x
	button.icon = button.get_meta(BESIDE_ICON) if fits else null
	if not fits:
		content = text_width
	var pad: float = maxf((button.size.x - content) * 0.5, BESIDE_PAD)
	for state: StringName in BUTTON_STATES:
		var style: StyleBox = button.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_left = pad
		style.content_margin_right = 0.0
		button.add_theme_stylebox_override(state, style)


static func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		press_feel(node as BaseButton)


static func _squash(button: BaseButton) -> void:
	GameSounds.play(&"click")
	button.pivot_offset = button.size * 0.5
	var tween: Tween = button.create_tween()
	tween.tween_property(button, "scale", Vector2.ONE * PRESSED_SCALE, 0.06).set_ease(Tween.EASE_OUT)


static func _spring(button: BaseButton) -> void:
	var tween: Tween = button.create_tween()
	tween.tween_property(button, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
