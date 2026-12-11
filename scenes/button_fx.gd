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


## Puts an icon on a button, above its text. No icon: the button stays text-only.
static func dress(button: Button, icon: Texture2D, icon_size: int = 44) -> void:
	if icon == null:
		return
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", icon_size)


static func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		press_feel(node as BaseButton)


static func _squash(button: BaseButton) -> void:
	button.pivot_offset = button.size * 0.5
	var tween: Tween = button.create_tween()
	tween.tween_property(button, "scale", Vector2.ONE * PRESSED_SCALE, 0.06).set_ease(Tween.EASE_OUT)


static func _spring(button: BaseButton) -> void:
	var tween: Tween = button.create_tween()
	tween.tween_property(button, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
