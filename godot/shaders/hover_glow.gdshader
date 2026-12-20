// The soft glow on whatever the pointer is over (what a click will touch):
// drawn on top of its own material, brighter round the edges, gently pulsing.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;

uniform vec4 glow : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform float fill = 0.14;       // all over
uniform float edge = 0.55;       // round the edges

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.8 + 0.2 * sin(TIME * 5.0);
	ALBEDO = glow.rgb * (fill + edge * fres) * pulse;
}
