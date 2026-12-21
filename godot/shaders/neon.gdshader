// Neon Night: scenery shading (like toon.gdshader, vertex colors) that
// glows in its own colors and swells gently on the music's beat (the
// global fdw_beat, counted by the Music autoload). Each spot pulses a
// little after the one before (phase_k, by its position), so stepping
// stones light up one after another. Also the lawn's faint neon grid.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/dither_fade.gdshaderinc"   // (faded out of the way in front of a zoomed-in dino)
#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)

global uniform float fdw_beat;
uniform vec4 tint : source_color = vec4(1.0);   // times the vertex colors (shapes made in the game have none)
uniform float glow = 1.4;          // how brightly it glows (over 1 blooms)
uniform float pulse = 0.5;         // how much brighter on each beat
uniform vec2 phase_k = vec2(0.09, 0.05);   // beats of delay per metre (x, z)
uniform float every = 1.0;         // pulse every this many beats
uniform float grid = 0.0;          // 1: no glow of its own, just a faint grid of lines
uniform vec4 grid_color : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float grid_step = 2.0;     // metres between grid lines
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float beat_pulse(float phase) {
	float b = fdw_beat / every - phase;
	return exp(-fract(b) * 3.5);   // a quick swell, then easing off till the next beat
}

void fragment() {
	dither_fade(FRAGCOORD.xy);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 c = COLOR.rgb * tint.rgb;
#else
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * tint.rgb;
#endif
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float p = beat_pulse(dot(world.xz, phase_k));
	if (grid > 0.5) {
		vec2 g = abs(fract(world.xz / grid_step + 0.5) - 0.5) * grid_step;
		float line = 1.0 - smoothstep(0.01, 0.035, min(g.x, g.y));
		float far = smoothstep(5.0, 15.0, length(world.xz));   // fades in toward the edges, faint round the dinos
		EMISSION = grid_color.rgb * line * (0.07 + 0.2 * far) * (0.75 + 0.25 * p);
		EMISSION += glow_on(c, world, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
	} else {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		float g = glow * 0.7;   // (no tone mapping in the browser: pale colors would wash out to white)
#else
		float g = glow;
#endif
		EMISSION = c * g * (1.0 + pulse * p) * COLOR.a;   // (alpha 0: a part that doesn't glow, like flower leaves)
		EMISSION += glow_on(c, world, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)) * (1.0 - COLOR.a);
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, 0.08, ndl) * smoothstep(0.35, 0.5, ATTENUATION);
	vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = 0.35 + 0.65 * smoothstep(-0.2, 0.4, ndl);
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	} else {
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
	}
}
