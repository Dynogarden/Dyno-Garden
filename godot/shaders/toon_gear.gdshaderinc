#include "res://shaders/dither_fade.gdshaderinc"

uniform vec4 main_color : source_color = vec4(0.8, 0.3, 0.3, 1.0);
uniform vec4 trim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 part_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float own = 0.0;            // 1: where vertex alpha is 0, the vertex color is just that color (petals, straw: tools/make_wear.py)
uniform float part_glass = 0.0;     // 1: the blue parts are glass (a glint)
// Patterns drawn on top (the bandanas): 0 = the model's own trim, 1 = solid,
// 2 = polka dots, 3 = diagonal stripes, 4 = gingham checks, in trim_color.
uniform float pattern = 0.0;
uniform float pattern_size = 0.075; // meters between dots / stripes / checks
uniform float by_uv = 0.0;          // 1: laid out by its UVs (what a dino sleeps in: Gear._nap_piece); 2: a scarf's stripes and knot
// 5 = equalizer bars bouncing to the music (the Neon Night bandana).
// How much the main / trim / part colors shine (neon), pulsing on the beat.
uniform vec3 glow = vec3(0.0);
uniform float pulse = 1.0;   // how much brighter on each beat (Tune.GEAR_PULSE)

uniform float shadow_strength = 0.28;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
uniform float rim = 0.15;
uniform float knit_dark = 0.86;

#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)
#include "res://shaders/flutter.gdshaderinc"
varying vec4 mask;
varying flat float v_glass;
varying vec3 local_pos;

void vertex() {
	mask = COLOR;
	local_pos = by_uv > 0.5 ? vec3(UV, 0.0) : VERTEX;
	VERTEX = fluttered(VERTEX, COLOR.a);
	v_glass = part_glass;
}

void fragment() {
	dither_fade(FRAGCOORD.xy);
	// A reshaped surface (shape keys stacked, e.g. the sleepy curl) can now
	// and then end up with no facing at all, which lights as pure black:
	// face the camera instead.
	if (!(dot(NORMAL, NORMAL) > 1e-6)) {
		NORMAL = VIEW;
	}
	NORMAL = normalize(NORMAL);
#ifdef TWO_SIDED
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
#endif
	float trim = smoothstep(0.4, 0.6, mask.r);
	float knot_line = 0.0;
	if (by_uv > 1.5) {
		float soft = fwidth(UV.x) * 0.7 + 1e-5;
		trim = smoothstep(-soft, soft, 0.5 - abs(mod(UV.x, 2.0) - 1.5));
		float ks = fwidth(UV.y) + 1e-5;
		trim *= smoothstep(-ks, ks, UV.y);
		knot_line = 1.0 - smoothstep(0.05, 0.05 + 1.5 * ks, abs(UV.y));
	}
	float petals = 0.0;
	float middle = 0.0;
	float leaf = 0.0;
	if (pattern > 5.5) {   // island flowers, by the shirt's UVs: 8 round, 3 rows, every other row shifted
		vec2 f = UV * vec2(8.0, 3.0);
		float row = floor(f.y);
		f.x += 0.5 * mod(row, 2.0);
		float seed = mod(floor(f.x), 8.0) * 3.7 + row * 11.3;
		vec2 q = fract(f) - 0.5 - 0.09 * vec2(sin(seed * 1.7), cos(seed * 2.3));
		float r = length(q);
		float turn = atan(q.y, q.x) + seed;
		float soft = length(fwidth(f)) + 1e-5;
		petals = 1.0 - smoothstep(-soft, soft, r - (0.20 + 0.10 * abs(cos(turn * 2.5))));
		middle = 1.0 - smoothstep(-soft, soft, r - 0.075);
		vec2 l = mat2(vec2(cos(seed), sin(seed)), vec2(-sin(seed), cos(seed))) * q;
		leaf = 1.0 - smoothstep(-soft, soft, abs(l.y) - 0.13 * (1.0 - pow(abs(l.x) / 0.44, 2.0)));
	} else if (pattern > 0.5) {
		vec2 g = local_pos.xy / pattern_size;
		float aa = fwidth(g.x) + fwidth(g.y);   // soft edges, no shimmer
		if (pattern < 1.5) {
			trim = 0.0;
		} else if (pattern < 2.5) {   // dots on a staggered grid
			vec2 q = vec2(g.x + 0.5 * floor(g.y), g.y);
			float d = length(fract(q) - 0.5);
			trim = 1.0 - smoothstep(0.24 - aa, 0.24 + aa, d);
		} else if (pattern < 3.5) {   // diagonal stripes
			float s = abs(fract((g.x + g.y) * 0.5) - 0.5);
			trim = 1.0 - smoothstep(0.17 - aa, 0.17 + aa, s);
		} else if (pattern > 4.5) {   // equalizer: rows of bars, each bouncing to its own height every beat
			vec2 e = local_pos.xy / (pattern_size * vec2(0.55, 1.6));
			float col = floor(e.x);
			float beat = floor(fdw_beat);
			float h = 0.25 + 0.65 * fract(sin(col * 12.9898 + beat * 78.233) * 43758.55);
			float bar = 1.0 - smoothstep(0.32 - aa, 0.32 + aa, abs(fract(e.x) - 0.5));
			trim = bar * (1.0 - smoothstep(h - aa, h + aa, fract(e.y)));
		} else {                      // gingham: crossing bands, darker where they cross
			float bx = 1.0 - smoothstep(0.25 - aa, 0.25 + aa, abs(fract(g.x * 0.5) - 0.5));
			float by = 1.0 - smoothstep(0.25 - aa, 0.25 + aa, abs(fract(g.y * 0.5) - 0.5));
			trim = (bx + by) * 0.5;
		}
	}
	float part = smoothstep(0.4, 0.6, mask.b);
	float knit = smoothstep(0.4, 0.6, mask.g);
	vec3 c = mix(main_color.rgb, trim_color.rgb, trim);
	if (pattern > 5.5) {
		vec3 bloom = mix(mix(c, c * vec3(0.62, 0.72, 0.62), leaf), part_color.rgb, petals);
		c = mix(mix(bloom, vec3(1.0, 0.68, 0.16), middle), c, trim);
	}
	c = mix(c, part_color.rgb, part);
	c *= mix(1.0, knit_dark, knit) * mix(1.0, 0.55, knot_line);
	if (own > 0.5 && mask.a < 0.5) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		c = pow(mask.rgb, vec3(1.0 / 2.2));   // (browsers work in plain screen colors)
#else
		c = mask.rgb;
#endif
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * fres * rim + part * v_glass * vec3(1.0) * fres * 0.35;
	if (glow.x + glow.y + glow.z > 0.0) {
		// Like the garden's neon: a quick swell on each beat, easing off till the next.
		float swell = (0.45 + pulse * exp(-fract(fdw_beat) * 3.5)) / (0.45 + pulse * 0.5);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		swell *= 0.7;
#endif
		vec3 g = main_color.rgb * glow.x * (1.0 - trim) * (1.0 - part) + trim_color.rgb * glow.y * trim * (1.0 - part) + part_color.rgb * glow.z * part;
		EMISSION += g * swell;
	}
	EMISSION += glow_on(c, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		// A lamp (the lanterns): a soft warm glow fading with distance,
		// not the sun's hard cartoon edge.
		float wrap = 0.35 + 0.65 * smoothstep(-0.2, 0.4, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	} else {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(0.0, 0.06, ndl) * smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
		if (v_glass > 0.5) {
			vec3 h = normalize(LIGHT + VIEW);
			float s = smoothstep(0.96, 0.97, dot(NORMAL, h)) * lit;
			SPECULAR_LIGHT += s * LIGHT_COLOR / PI * 0.9;
		}
	}
}
