// A spotlight's beam and the pool of light it makes on the floor (Dino
// Storage): light added over what's behind it, soft at the edges.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float strength = 0.3;
uniform bool pool = false;   // the round pool on the floor, instead of the beam

void fragment() {
	float k;
	if (pool) {
		float r = length(UV - vec2(0.5)) * 2.0;
		k = 1.0 - smoothstep(0.55, 1.0, r);
	} else {
		float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float down = clamp(UV.y * 2.0, 0.0, 1.0);   // (a cylinder's side is the top half of its UVs)
		k = pow(edge, 1.6) * mix(1.0, 0.16, pow(down, 0.7)) * (1.0 - smoothstep(0.85, 1.0, down));
	}
	ALBEDO = color.rgb * k * strength;
}
