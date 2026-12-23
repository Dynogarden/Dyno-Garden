// The audience: dino skin (like toon_dino.gdshader, without its extras) on
// tiny models, each with its own color, moving on its own (crowd_move).
shader_type spatial;
render_mode cull_back;
#include "res://shaders/crowd_move.gdshaderinc"

uniform vec4 tummy_color : source_color = vec4(0.94, 0.92, 0.85, 1.0);
uniform vec4 accent_cool : source_color = vec4(0.92, 0.96, 1.0, 1.0);
uniform float accent_pale = 0.72;
uniform float shadow_strength = 0.28;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
varying flat vec3 own_color;

void vertex() {
	own_color = INSTANCE_CUSTOM.rgb;
	vec3 n = NORMAL;
	VERTEX = crowd_move(VERTEX, UV, INSTANCE_CUSTOM.a, MODEL_MATRIX, n);
	NORMAL = n;
}

void fragment() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 c = own_color;
#else
	vec3 c = pow(own_color, vec3(2.2));   // (picked as a screen color)
#endif
	vec3 main = c;
	c = mix(c, tummy_color.rgb, smoothstep(0.4, 0.6, COLOR.r));
	c = mix(c, mix(main, accent_cool.rgb, accent_pale), smoothstep(0.4, 0.6, COLOR.b));
	c = mix(c, vec3(0.03), step(0.6, min(COLOR.r, min(COLOR.g, COLOR.b))));   // (eyes)
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
	}
}
