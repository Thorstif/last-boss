class_name DevInput
extends RefCounted
## Synthetic input shared by scenarios and the dev bridge.
##
## Positions are window pixels, which match screenshot pixels as long as the
## project's stretch mode is "canvas_items" or "disabled" (see project.godot.snippet).
## Events go through Input.parse_input_event(), so they reach _input,
## _unhandled_input and GUI controls exactly like real input.


static func tap(tree: SceneTree, screen_pos: Vector2, hold_seconds: float = 0.0) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = screen_pos
	motion.global_position = screen_pos
	Input.parse_input_event(motion)
	await tree.process_frame
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = screen_pos
		click.global_position = screen_pos
		Input.parse_input_event(click)
		await tree.process_frame
		if pressed and hold_seconds > 0.0:
			await tree.create_timer(hold_seconds).timeout


static func press_action(tree: SceneTree, action: StringName) -> void:
	if not InputMap.has_action(action):
		push_error("DevInput: unknown input action '%s'" % action)
		return
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await tree.process_frame
