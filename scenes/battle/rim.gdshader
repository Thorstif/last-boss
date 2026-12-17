// A soft light along a figure's edges, warm as if the wall torches caught them, added over it
// as a second pass, so figures stand off the floor. Edges are where the surface turns away from the camera (fresnel). Unlit, so it shows the
// same under any light, and cheap: one dot product per pixel.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.66, 0.36, 1.0);
// How bright the very edge gets, and how tightly the light hugs it (higher: thinner).
uniform float strength : hint_range(0.0, 2.0) = 1.1;
uniform float tightness : hint_range(0.5, 8.0) = 5.0;
// The figure's own opacity, so the edge fades with it.
uniform float alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	ALBEDO = rim_color.rgb;
	ALPHA = pow(1.0 - facing, tightness) * strength * alpha;
}
