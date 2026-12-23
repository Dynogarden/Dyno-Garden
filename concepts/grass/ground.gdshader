// Draft: the lawn (toon.gdshader plus the painted greens).
// Scenery: the same flat cartoon shading as the dinos, colored by the
// model's vertex colors (painted in Blender) times a tint.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/dither_fade.gdshaderinc"   // (faded out of the way in front of a zoomed-in dino)
#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)

#include "res://grass/grass.gdshaderinc"
uniform float deep_lawn = 0.0;
uniform vec3 deep_base = vec3(0.2, 0.66, 0.36);

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform bool use_texture = false;                         // the bridge's baked wood grain
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform float emit = 0.0;                                 // lanterns glow
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
uniform vec4 tint : source_color = vec4(1.0);   // per object (unripe fruit look greener)
uniform float glow = 0.0;                        // huge fruit shine
uniform float gloss = 0.0;                       // a crisp cartoon highlight (the apple's glossy coat)
uniform float sheen = 0.0;                       // a soft light rim (the peach's velvety skin)
// Trees and bushes dressed for their garden (Tune.GARDENS "plants"): green
// leaves recolored toward leaf_tint (keeping their light and shade), and
// powdery snow on everything facing up.
uniform vec4 leaf_tint : source_color = vec4(1.0);
uniform float leaf_amount = 0.0;
uniform float snow = 0.0;
uniform vec4 snow_color : source_color = vec4(0.95, 0.97, 1.0, 1.0);

varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	dither_fade(FRAGCOORD.xy);
	vec3 c = albedo.rgb * tint.rgb;
	if (use_vertex_color) {
		// The Blender colors were picked as screen colors: turn them to linear.
		// (Not in the web's renderer, Compatibility: it lights in screen colors.)
		vec3 v = COLOR.rgb;
		float grassy = smoothstep(0.04, 0.14, v.g - max(v.r, v.b));   // (not the stone rims)
		vec3 lawn = mix(v, deep_base * v.g / 0.86, deep_lawn);
		v = mix(v, greens(lawn, world_pos.xz), grassy);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		c *= v;
#else
		c *= pow(v, vec3(2.2));
#endif
	}
	if (use_texture) {
		c *= texture(albedo_tex, UV).rgb;
	}
	if (leaf_amount > 0.0) {
		float green = smoothstep(0.02, 0.12, COLOR.g - max(COLOR.r, COLOR.b));
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		vec3 leaf = leaf_tint.rgb * clamp(lum / 0.25, 0.35, 2.2);
		c = mix(c, leaf, green * leaf_amount);
	}
	if (snow > 0.0) {
		vec3 wn = normalize(world_n);
		float wobble = 0.08 * sin(world_pos.x * 7.0 + world_pos.z * 3.0) * sin(world_pos.z * 6.0 - world_pos.x * 2.0);
		float s = smoothstep(0.42, 0.55, wn.y + wobble) * snow;
		c = mix(c, snow_color.rgb, s);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * glow * (0.5 + 0.5 * sin(TIME * 3.0)) + c * emit;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += vec3(1.0, 0.94, 0.9) * smoothstep(0.25, 0.6, rim) * sheen * 0.45;
	EMISSION += glow_on(c, world_pos, normalize(world_n));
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
		if (gloss > 0.0) {
			// One small, hard-edged white highlight, like a painted shine.
			vec3 h = normalize(LIGHT + VIEW);
			float s = smoothstep(0.988, 0.994, dot(NORMAL, h));
			SPECULAR_LIGHT += s * gloss * LIGHT_COLOR * ATTENUATION;
		}
	}
}
