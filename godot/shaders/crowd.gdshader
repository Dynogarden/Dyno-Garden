// The audience: dino skin (like toon_dino.gdshader, without its extras) on
// tiny models, each with its own color, moving on its own (crowd_move).
shader_type spatial;
render_mode cull_back;
#include "res://shaders/crowd_move.gdshaderinc"

uniform float shadow_strength = 0.28;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
varying flat vec3 own_color;
varying flat vec3 accent;
varying flat vec3 nails;

void vertex() {
	own_color = INSTANCE_CUSTOM.rgb;
	// Its accent color: one of the main color's harmonies (Tune.HARMONY), and nails from black to white, about as light as itself (Look.nails).
	float turn = radians(30.0 * float[](1.0, 11.0, 3.0, 6.0, 9.0, 4.0, 8.0, 5.0, 7.0)[int(fract(INSTANCE_CUSTOM.a * 53.7) * 9.0)]);
	vec3 gray = vec3(0.57735);
	accent = clamp(own_color * cos(turn) + cross(gray, own_color) * sin(turn) + gray * dot(gray, own_color) * (1.0 - cos(turn)), 0.0, 1.0);
	accent = mix(vec3(dot(accent, vec3(0.30, 0.59, 0.11))), accent, 0.68);
	float light = dot(own_color, vec3(0.30, 0.59, 0.11)) * 1.35 - 0.13;
	nails = mix(mix(vec3(0.18, 0.16, 0.18), vec3(0.58, 0.46, 0.36), smoothstep(0.17, 0.38, light)), mix(vec3(0.90, 0.84, 0.72), vec3(0.96, 0.95, 0.93), smoothstep(0.77, 0.95, light)), clamp((light - 0.38) / 0.39, 0.0, 1.0));
	vec3 n = NORMAL;
	VERTEX = crowd_move(VERTEX, UV, INSTANCE_CUSTOM.a, MODEL_MATRIX, n);
	NORMAL = n;
}

void fragment() {
	// The wings: close to what Look.pale makes of its color (Tune.PALE: refit this if that changes).
	vec3 pale = own_color * 0.382 - dot(own_color, vec3(0.30, 0.59, 0.11)) * 0.234 + 0.765;
	vec3 c = mix(own_color, mix(own_color, pale, 0.5), smoothstep(0.4, 0.6, COLOR.r));   // (the tummy: half as much, Tune.TUMMY)
	c = mix(c, pale, smoothstep(0.4, 0.6, COLOR.b));
	c = mix(accent, c, COLOR.a);
	c = mix(c, nails, step(0.6, min(COLOR.r, COLOR.g)));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = pow(c, vec3(2.2));   // (picked as a screen color)
#endif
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
