// Glowing things lighting up what's round them (Neon Night's strips, bulbs,
// mushrooms, crystals...): scripts/glow.gd keeps up to fdw_glow_count lamps
// in a little data texture (row 0: where, and how far it reaches; row 1:
// its color times its strength, pulsing on the beat). Each is a soft pool
// of colored light, brighter on the side facing it. No real lights: a
// phone couldn't draw dozens of them.
#ifndef GLOW_LIGHT
#define GLOW_LIGHT

global uniform sampler2D fdw_glow : filter_nearest;
global uniform int fdw_glow_count;
global uniform float fdw_glow_spill;   // how much colored light lands even on dark things (the night lawn)

// The light reaching a point (world position, world normal).
vec3 glow_light(vec3 world, vec3 n) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < fdw_glow_count; i++) {
		vec4 a = texelFetch(fdw_glow, ivec2(i, 0), 0);
		vec3 d = a.xyz - world;
		float dist = length(d);
		if (dist < a.w) {
			float f = 1.0 - dist / a.w;
			float face = 0.35 + 0.65 * smoothstep(-0.3, 0.5, dot(n, d / max(dist, 0.001)));
			sum += texelFetch(fdw_glow, ivec2(i, 1), 0).rgb * f * f * face;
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
