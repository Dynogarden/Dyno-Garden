// The Neon Night portal's inside: soft pink and cyan swirls turning slowly
// round the middle, see-through toward the edge, brighter on the beat.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://shaders/dither_fade.gdshaderinc"   // (faded out of the way in front of a zoomed-in dino)

global uniform float fdw_beat;
uniform vec4 a : source_color = vec4(1.0, 0.45, 0.85, 1.0);
uniform vec4 b : source_color = vec4(0.40, 0.92, 1.0, 1.0);

void fragment() {
	dither_fade(FRAGCOORD.xy);
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float swirl = sin(ang * 3.0 + r * 9.0 - TIME * 1.2) * 0.5 + 0.5;
	vec3 c = mix(a.rgb, b.rgb, swirl);
	c = mix(c, vec3(1.0), smoothstep(0.35, 0.0, r) * 0.6);
	float beat = exp(-fract(fdw_beat) * 3.0);
	ALBEDO = c * (1.1 + 0.3 * beat);
	ALPHA = (0.35 + 0.35 * swirl) * smoothstep(1.0, 0.7, r) + smoothstep(0.3, 0.0, r) * 0.4;
}
