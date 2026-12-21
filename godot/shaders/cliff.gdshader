// The cliffs: scenery shading (like toon.gdshader, vertex colors) that
// phases out wherever it would hide the garden from the camera.
shader_type spatial;
render_mode cull_disabled;   // (two-sided: seen from behind, the ink outline mustn't show as a black slab)
#include "res://shaders/fade_near.gdshaderinc"
#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)

uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	fade_discard(world, CAMERA_POSITION_WORLD, FRAGCOORD.xy);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = COLOR.rgb;   // (the web's renderer lights in screen colors)
#else
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
#endif
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = glow_on(ALBEDO, world, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		// A lamp (the lanterns): a soft warm glow fading with distance,
		// not the sun's hard cartoon edge.
		float wrap = 0.35 + 0.65 * smoothstep(-0.2, 0.4, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	} else {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(0.0, 0.08, ndl) * smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
	}
}
