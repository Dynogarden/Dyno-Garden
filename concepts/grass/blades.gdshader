// Draft: clumps of grass blades, the color of the lawn under them.
shader_type spatial;
render_mode cull_disabled;
#include "res://grass/grass.gdshaderinc"
uniform vec3 base = vec3(0.6, 0.86, 0.38);
uniform float tip_light = 0.07;
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
varying vec2 at;
varying float up;

void vertex() {
	at = MODEL_MATRIX[3].xz;
	up = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += up * up * 0.05 * sin(TIME * 1.6 + w.x * 0.6 + w.z * 0.4);
	NORMAL = vec3(0.0, 1.0, 0.0);   // (lit just like the ground)
}

void fragment() {
	vec3 c = greens(base, at) * (1.0 + tip_light * up);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = pow(c, vec3(2.2));
#endif
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
	}
}
