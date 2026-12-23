// Glowing things lighting up what's round them (Neon Night's strips, bulbs,
// mushrooms, crystals...). Each is a soft pool of colored light, brighter on
// the side facing it, swelling on the music's beat. No real lights: a phone
// couldn't draw dozens of them. scripts/glow.gd keeps two little data
// textures: the lamps (row 0: where, and how far it reaches; row 1: its color
// times its strength, and how much it pulses), and a map of the garden in
// cells, each listing the few lamps that reach it (two texels of four numbers:
// lamp + 1, or 0 for no more). So a pixel only looks at the lamps beside it.
#ifndef GLOW_LIGHT
#define GLOW_LIGHT

global uniform sampler2D fdw_glow : filter_nearest;
global uniform sampler2D fdw_glow_cells : filter_nearest;
global uniform int fdw_glow_count;
global uniform float fdw_glow_spill;   // how much colored light lands even on dark things (the night lawn)
global uniform float fdw_beat;         // beats of the music so far

const float GLOW_CELL = 2.0;           // (scripts/glow.gd CELL and SIDE)
const int GLOW_SIDE = 28;

// The light reaching a point (world position, world normal).
vec3 glow_light(vec3 world, vec3 n) {
	ivec2 cell = ivec2(floor(world.xz / GLOW_CELL)) + GLOW_SIDE / 2;
	if (cell.x < 0 || cell.y < 0 || cell.x >= GLOW_SIDE || cell.y >= GLOW_SIDE) {
		return vec3(0.0);
	}
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		vec4 four = texelFetch(fdw_glow_cells, ivec2(cell.x * 2 + k, cell.y), 0);
		for (int j = 0; j < 4; j++) {
			int i = int(four[j] * 255.0 + 0.5) - 1;
			if (i < 0) {
				return sum;
			}
			vec4 a = texelFetch(fdw_glow, ivec2(i, 0), 0);
			vec3 d = a.xyz - world;
			float dist = length(d);
			if (dist < a.w) {
				float f = 1.0 - dist / a.w;
				float face = 0.35 + 0.65 * smoothstep(-0.3, 0.5, dot(n, d / max(dist, 0.001)));
				vec4 c = texelFetch(fdw_glow, ivec2(i, 1), 0);
				float beat = exp(-fract(fdw_beat - dot(a.xz, vec2(0.09, 0.05))) * 3.5);   // (like neon.gdshader's pulse)
				sum += c.rgb * (1.0 + c.a * beat) * f * f * face;
			}
		}
	}
	return sum;
}

// What to add to EMISSION for a surface of color c: its own color lit, plus
// a little of the light's color.
vec3 glow_on(vec3 c, vec3 world, vec3 n) {
	if (fdw_glow_count == 0) {
		return vec3(0.0);
	}
	vec3 g = glow_light(world, n);
	return (c + fdw_glow_spill) * g;
}

#endif
