#include "res://shaders/dither_fade.gdshaderinc"

uniform vec4 main_color : source_color = vec4(0.8, 0.3, 0.3, 1.0);
uniform vec4 trim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 part_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float part_glass = 0.0;     // 1: the blue parts are glass (a glint)
// Patterns drawn on top (the bandanas): 0 = the model's own trim, 1 = solid,
// 2 = polka dots, 3 = diagonal stripes, 4 = gingham checks, in trim_color.
uniform float pattern = 0.0;
uniform float pattern_size = 0.075; // meters between dots / stripes / checks
// 5 = equalizer bars bouncing to the music (the Neon Night bandana).
// How much the main / trim / part colors shine (neon), pulsing on the beat.
uniform vec3 glow = vec3(0.0);
uniform float pulse = 1.0;   // how much brighter on each beat (Tune.GEAR_PULSE)

uniform float shadow_strength = 0.28;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
uniform float rim = 0.15;
uniform float knit_dark = 0.86;

#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)
#include "res://shaders/under_head.gdshaderinc"
#include "res://shaders/ink_width.gdshaderinc"
varying vec4 mask;
varying flat float v_glass;
varying vec3 local_pos;

void vertex() {
	mask = COLOR;
	local_pos = VERTEX;
	nap_p = VERTEX + nap_at;
	v_glass = part_glass;
}

void fragment() {
	dither_fade(FRAGCOORD.xy);
	float edge_ink = 0.0;   // (the ink line where it goes under a sleeping head)
	if (nap > 0.0) {
		float past = past_head(nap_p);
		float px = fwidth(past);
		if (past < 0.0) {
			discard;
		}
		edge_ink = 1.0 - smoothstep(-0.6, 0.6, past / max(px, 1e-6) - 2.9 * ink_scale(-VERTEX.z) * VIEWPORT_SIZE.y / 720.0);
	}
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
	if (pattern > 0.5) {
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
	c = mix(c, part_color.rgb, part);
	c *= mix(1.0, knit_dark, knit);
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
	c *= 1.0 - edge_ink;
	ALBEDO *= 1.0 - edge_ink;
	EMISSION *= 1.0 - edge_ink;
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
