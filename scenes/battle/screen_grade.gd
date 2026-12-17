class_name ScreenGrade
extends CanvasLayer
## A colour grade over the board, under the HUD. As Resolve nears and builds, the room warms
## toward red and its edges darken (`set_tension`); on a defeat the world drains to grey
## (`drain`). It reads the screen, so it switches itself off while there is nothing to grade.

const SHADER: String = """
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float tension : hint_range(0.0, 1.0) = 0.0;
uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform vec3 warm = vec3(1.25, 0.72, 0.55);

void fragment() {
	vec3 colour = texture(screen_texture, SCREEN_UV).rgb;
	colour = mix(colour, colour * warm, 0.45 * tension);
	vec2 from_centre = (SCREEN_UV - 0.5) * vec2(1.0, 1.15);
	float edge = smoothstep(0.28, 0.78, length(from_centre));
	colour *= 1.0 - edge * 0.65 * tension;
	float lum = dot(colour, vec3(0.299, 0.587, 0.114));
	colour = mix(colour, vec3(lum) * 0.8, grey);
	COLOR = vec4(colour, 1.0);
}
"""
const TENSION_SECONDS: float = 1.2
const DRAIN_SECONDS: float = 0.9

var _rect: ColorRect
var _material: ShaderMaterial
var _tension: float = 0.0
var _grey: float = 0.0
var _tween: Tween


func _init() -> void:
	layer = 0  # over the 3D board, under the HUD (layer 1)
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_rect = ColorRect.new()
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)


## Eases the room toward `amount` of tension (0 calm, 1 at its worst; Feel.tension).
func set_tension(amount: float) -> void:
	if is_equal_approx(amount, _tension):
		return
	_tension = amount
	_animate("tension", amount, TENSION_SECONDS)


## The world drains of colour: the boss has fallen.
func drain() -> void:
	_grey = 1.0
	_animate("grey", 1.0, DRAIN_SECONDS)


## Back to normal at once, for a new fight.
func reset() -> void:
	if _tween != null:
		_tween.kill()
	_tension = 0.0
	_grey = 0.0
	_material.set_shader_parameter("tension", 0.0)
	_material.set_shader_parameter("grey", 0.0)
	_rect.visible = false


## Behind the title (BattleWarmup): drawn under everything else on screen, at no tension, so its
## shader is ready before the fight first needs it; or back to normal.
func warm(on: bool) -> void:
	reset()
	layer = -1 if on else 0
	_rect.visible = on


## {"tension", "grey"} as aimed for, for traces.
func state() -> Dictionary:
	return {"tension": snappedf(_tension, 0.01), "grey": _grey}


func _animate(parameter: String, target: float, seconds: float) -> void:
	_rect.visible = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(value: float) -> void: _material.set_shader_parameter(parameter, value),
		float(_material.get_shader_parameter(parameter)), target, seconds)
	_tween.tween_callback(func() -> void: _rect.visible = _tension > 0.0 or _grey > 0.0)
