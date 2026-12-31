// Dino skin: flat cartoon colors with one soft shadow band, like the
// owner's drawings. The models carry a hidden mask in their vertex colors:
// red = the tummy's color (chest, belly), green = darker speckles, blue = the
// wings' color; red and blue together = the pink heart. And in their UVs
// (tools/accents.py): x = how much of the accent color shows, y = horns and nails (1), or a leg, arm, tail or frill (a
// little): there x runs from where the band of rich color starts (0) to the tip (1). Each dino sets its own colors
// (uniforms, so every dino shares one material). What alpha leaves out: the
// freckles only a grown blob has.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/dither_fade.gdshaderinc"
#include "res://shaders/under_hat.gdshaderinc"

uniform vec4 main_color : source_color = vec4(0.502, 0.659, 0.627, 1.0);
uniform vec4 tummy_color : source_color = vec4(0.94, 0.92, 0.85, 1.0);
uniform vec4 wing_color : source_color = vec4(0.84, 0.93, 0.99, 1.0);
uniform vec4 accent_color : source_color = vec4(0.84, 0.6, 0.5, 1.0);
uniform vec4 band_color : source_color = vec4(0.4, 0.66, 0.6, 1.0);   // a richer version of its main color (Look.rich): a soft band before the accent color
uniform float band_wide = 1.0;      // …this much as wide as usual
uniform vec4 nail_color : source_color = vec4(0.94, 0.92, 0.85, 1.0);
uniform vec4 heart_color : source_color = vec4(0.97, 0.52, 0.70, 1.0);
uniform float flash = 0.0;          // a pink glow when petted (0 to 1)
uniform float grown = 0.0;          // how far a blob has its grown shape: freckles come in down its back (Tune.GROWN)
uniform float accent_in = 0.0;      // the accent color keeps back this much (0 to 1; minus: it's there from the start)
uniform vec2 later = vec2(0.0);     // paint that only comes with a second evolution (minus numbers in the UVs): how much of x's and of y's shows
uniform float rings = 0.0;          // …and how much of the rings on a flyno's tail shows (UV2.y)
uniform float bib_off = 0.0;        // how much of the pale patch on a flyno's chest is gone (UV2.y there): under Power's mane
uniform float specks = 1.0;         // how much of its speckles show
uniform float fades = 0.0;          // …a swim dino's: how much the ones on its sides (marked in the alpha) are gone, but not its cheeks and ears
uniform float finish = 0.0;         // 0 plain, 1 Pearl, 2 Opal: pearl with glitter (Tune.FINISH_IDS)
uniform float sheen_much = 1.0;     // how much of pearl's soft glow shows (legs: less, or it would show where they join the body)

uniform float shadow_strength = 0.28;        // how much darker the shadow band is
uniform float speck_dark = 0.84;             // speckles are this much of the skin color
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);  // shadows lean cool, like hand shading
uniform float rim = 0.18;                    // a soft light edge

#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)
varying vec4 mask;
varying vec2 extra;
varying float also;
varying flat float v_finish;
varying vec3 v_world;
varying vec3 v_at;      // where this is on the part itself: the glitter stays put on the skin
varying vec3 v_tilt;    // glitter: which way the fleck here faces…
varying vec4 v_fleck;   // …its color, and how much of it is here…
varying float v_star;   // …and a little four-pointed gleam round it, for when it flashes brightest

void vertex() {
	mask = COLOR;
	extra = UV;
	also = UV2.y;
	v_finish = finish;
	v_tucked = tucked(UV2.x);
	v_at = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Round the soft colors of the inside of a shell: pink, peach, sky, lavender.
vec3 shell(float t) {
	t = fract(t) * 4.0;
	const vec3 pink = vec3(1.0, 0.50, 0.68);
	vec3 a = t < 1.0 ? pink : (t < 2.0 ? vec3(1.0, 0.76, 0.60) : (t < 3.0 ? vec3(0.48, 0.86, 0.98) : vec3(0.62, 0.56, 1.0)));
	vec3 b = t < 1.0 ? vec3(1.0, 0.76, 0.60) : (t < 2.0 ? vec3(0.48, 0.86, 0.98) : (t < 3.0 ? vec3(0.62, 0.56, 1.0) : pink));
	return mix(a, b, smoothstep(0.0, 1.0, fract(t)));
}

// Glitter: every fleck is a tiny mirror fixed to the skin, tilted its own way. It only flashes when it
// throws a light into the camera: this much of it.
float flash_of(vec3 l, vec3 v) {
	float a = max(dot(v_tilt, normalize(l + v)), 0.0);
	float bright = smoothstep(0.965, 0.995, a);
	return v_fleck.a * (bright + smoothstep(0.86, 0.97, a) * 0.10) + v_star * bright * bright * 0.9;
}

// One size of flecks: at most one in each little box of space, never reaching past its box, so
// one look is enough (phones). The boxes stand askew so no rows show.
void flecks(vec3 at, float many, float size, float stars, vec3 normal, mat4 to_view, float shows, inout vec4 fleck, inout float gleam, inout vec3 tilt) {
	const mat3 askew = mat3(vec3(0.36, 0.48, -0.8), vec3(-0.8, 0.6, 0.0), vec3(0.48, 0.64, 0.6));
	vec3 q = askew * at * many + 57.0;
	float w = max(length(fwidth(q)), 0.02);
	vec3 h = hash33(floor(q));
	float room = mix(0.27, 0.36, stars);
	vec3 to = fract(q) - mix(vec3(room), vec3(1.0 - room), fract(h * vec3(13.7, 29.3, 41.1) + h.yzx * 5.3));
	float far = length(to);
	shows *= step(0.08, h.y) * smoothstep(1.9, 0.7, w);
	size *= 0.6 + 0.7 * h.x;
	float here = (1.0 - smoothstep(size - w * 0.5, size + w * 0.5, far)) * shows;
	vec2 a = abs((to_view * vec4(to * askew, 0.0)).xy);
	float star = max(exp(-a.x * 7.0 - a.y * 46.0), exp(-a.y * 7.0 - a.x * 46.0)) * smoothstep(room, room * 0.5, far) * shows * stars;
	if (max(here, star) > max(fleck.a, gleam)) {
		vec3 own = fract(h * vec3(17.3, 31.7, 23.9) + h.zxy * 7.1) * 2.0 - 1.0;
		tilt = normalize(normal + normalize((to_view * vec4(own, 0.0)).xyz) * length(own) * 0.5);
		fleck = vec4(shell(h.z * 3.0), here);
		gleam = star;
	}
}

void fragment() {
	dither_fade(FRAGCOORD.xy);
	if (v_tucked > 0.5) {
		discard;
	}
	// A reshaped surface (shape keys stacked, e.g. the sleepy curl) can now
	// and then end up with no facing at all, which lights as pure black:
	// face the camera instead.
	if (!(dot(NORMAL, NORMAL) > 1e-6)) {
		NORMAL = VIEW;
	}
	NORMAL = normalize(NORMAL);
	float pale = smoothstep(0.4, 0.6, mask.r) * (1.0 - bib_off * also);
	float wing = smoothstep(0.4, 0.6, mask.b);
	float nail = smoothstep(0.4, 0.6, extra.y);
	float speck = smoothstep(0.4, 0.6, max(mask.g * specks * (1.0 - fades * (1.0 - mask.a)), (1.0 - mask.a) * grown)) * (1.0 - pale) * (1.0 - max(extra.x, 0.0));
	// (The numbers here are accents.py's BAND, FADE and SMALL.)
	float x = clamp(extra.x, 0.0, 1.0);
	float banded = smoothstep(0.02, 0.08, extra.y);
	float band = banded * (1.0 - smoothstep(0.0, 0.35 * band_wide, abs(x - 0.35)));
	float tips = mix(smoothstep(0.38, 1.0, 0.5 - sin(asin(1.0 - 2.0 * x) / 3.0)), smoothstep(0.43, 1.0, x), banded);
	vec3 c = mix(main_color.rgb, tummy_color.rgb, pale);
	c = mix(c, wing_color.rgb, wing);
	float tint = clamp((tips - accent_in) / (1.0 - accent_in), 0.0, 1.0);
	tint = max(tint, max(max(-extra.x, 0.0) * later.x, max(-extra.y, 0.0) * later.y));
	tint = max(tint, also * rings);
	c = mix(c, band_color.rgb, band);
	c = mix(c, accent_color.rgb, tint);
	c = mix(c, nail_color.rgb, nail);
	c = mix(c, heart_color.rgb, pale * wing);   // red + blue: the tail's pink heart
	c *= mix(1.0, speck_dark, speck);
	c = mix(c, vec3(1.0, 0.62, 0.78), flash * 0.35);
	float skin = 1.0 - nail;
	float white_one = 0.0;
	if (v_finish > 0.5) {
		// (Nothing can be lighter than white: a nearly white dino is painted a touch deeper, so the sheen shows.)
		white_one = smoothstep(0.68, 0.85, dot(main_color.rgb, vec3(0.3, 0.6, 0.1))) * (1.0 - wing) * skin;
		c *= mix(vec3(1.0), vec3(0.88, 0.885, 0.92), white_one);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * fres * rim;
	if (v_finish > 0.5) {
		// Pearl: the soft colors of the inside of a shell, drifting round the edges as it turns.
		float edge = smoothstep(0.10, 0.80, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		vec3 p = shell(edge * 0.75 + up * 0.35 + 0.1);
		ALBEDO = mix(c, mix(p, c * p * 1.5, 0.35), (0.05 + 0.47 * edge) * skin);
		EMISSION += p * edge * 0.10 * skin;
		if (v_finish > 1.5) {   // Opal: glitter over the pearl
			vec4 fleck = vec4(0.0);
			vec3 tilt = NORMAL;
			float gleam = 0.0;
			mat4 to_view = VIEW_MATRIX * MODEL_MATRIX;
			flecks(v_at, 12.0, 0.15, 1.0, NORMAL, to_view, skin, fleck, gleam, tilt);
			flecks(v_at.zxy + 3.1, 20.0, 0.17, 0.0, NORMAL, to_view, skin, fleck, gleam, tilt);
			flecks(v_at.yzx + 7.7, 33.0, 0.21, 0.0, NORMAL, to_view, skin, fleck, gleam, tilt);
			ALBEDO = mix(ALBEDO, mix(ALBEDO, fleck.rgb, mix(0.13, 0.42, white_one)), fleck.a);
			v_fleck = fleck;
			v_star = gleam;
			v_tilt = tilt;
		}
	}
	EMISSION += glow_on(c, v_world, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		// A lamp (the lanterns): a soft warm glow fading with distance,
		// not the sun's hard cartoon edge.
		float wrap = 0.35 + 0.65 * smoothstep(-0.2, 0.4, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
		if (v_finish > 1.5) {   // glitter by lantern light
			SPECULAR_LIGHT += mix(v_fleck.rgb, vec3(1.0), 0.5) * flash_of(LIGHT, VIEW) * smoothstep(-0.1, 0.2, dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI * 4.0;
		}
	} else {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(0.0, 0.06, ndl) * smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
		if (v_finish > 0.5) {
			// Pearl's soft glow, in a lighter version of its own color; and glitter in the sun (none in the shade).
			float glow = pow(smoothstep(0.66, 1.0, max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0)), 2.0) * 0.45;
			SPECULAR_LIGHT += mix(ALBEDO, vec3(1.0), 0.45) * glow * smoothstep(0.0, 0.35, ndl) * lit * sheen_much * (1.0 - smoothstep(0.4, 0.6, extra.y) * 0.7) * LIGHT_COLOR / PI;
			if (v_finish > 1.5) {
				SPECULAR_LIGHT += mix(v_fleck.rgb, vec3(1.0), 0.5) * flash_of(LIGHT, VIEW) * smoothstep(-0.05, 0.15, ndl) * lit * LIGHT_COLOR / PI * 4.0;
			}
		}
	}
}
