// Glass (Neon Night's terrarium dome): almost clear, a soft pale rim where
// it curves away from you, and a little shine.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
#include "res://shaders/dither_fade.gdshaderinc"   // (faded out of the way in front of a zoomed-in dino)

uniform vec4 rim_color : source_color = vec4(0.80, 0.92, 1.0, 1.0);

void fragment() {
	dither_fade(FRAGCOORD.xy);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float shine = smoothstep(0.92, 1.0, dot(NORMAL, normalize(vec3(-0.4, 0.6, 0.7))));
	ALBEDO = rim_color.rgb;
	ALPHA = 0.08 + rim * 0.55 + shine * 0.5;
}
