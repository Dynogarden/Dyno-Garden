// The Waterfall Slide: the gardens' waterfalls (waterfall.gdshader) as a
// track. White streaks running down turquoise water, a foaming lip, lapping
// foam down both sides, and froth where it lands in the sea. UV.x is meters
// from its middle, UV.y meters along it.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 water : source_color = vec4(0.27, 0.78, 0.85, 1.0);
uniform vec4 foam : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform float half_wide = 3.85;   // to where the side foam starts
uniform float foot = 40.0;        // meters along it to the sea
uniform float speed = 5.0;        // how fast the streaks fall (m a second)
uniform float shadow_strength = 0.24;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {   // (a hair nearer the camera than the ground: raceway_track.gdshader)
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.0004;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float x = UV.x * 1.9 + 0.12 * sin(UV.y * 0.9);
	float col = floor(x);
	float r = hash(col + 31.0);
	float v = fract((UV.y - TIME * speed * (0.75 + 0.5 * r)) / 5.5 + r * 7.0);
	float inside = fract(x) - 0.5;
	float fat = 0.13 + 0.17 * hash(col + 7.0);
	// Each streak is a long drop: round and wide at its foot, thin at its tail.
	float tip = clamp((v - 0.84) / 0.11, 0.0, 1.0);
	float body = smoothstep(0.2, 0.84, v) * sqrt(1.0 - tip * tip);
	float aa = fwidth(x) + 0.05;
	float line = body > 0.0 ? (1.0 - smoothstep(fat * body - aa, fat * body + aa, abs(inside))) * step(0.02, body) : 0.0;
	line *= step(0.3, r);
	float side = abs(UV.x);
	vec3 c = mix(water.rgb, water.rgb * 0.86, smoothstep(half_wide * 0.55, half_wide, side) * 0.6);   // a little deeper at the sides
	c = mix(c, foam.rgb, line * 0.88);
	// Foam lapping down both sides (all the way out to its edge).
	float lap = half_wide - 0.02 - 0.16 * abs(sin(UV.y * 1.3 - TIME * 3.0 + sign(UV.x))) - 0.07 * sin(UV.y * 3.1 - TIME * 5.0);
	float ax = fwidth(UV.x) + 0.02;
	c = mix(c, foam.rgb, smoothstep(lap - ax, lap + ax, side));
	// Froth: the foot of it breaks up into foam, more the nearer the sea.
	float up = foot - UV.y;
	float churn = 0.9 * sin(UV.x * 2.1 + TIME * 2.2) * sin(UV.x * 0.9 - TIME * 1.3) + 0.45 * sin(UV.x * 5.3 - TIME * 4.1);
	c = mix(c, foam.rgb, smoothstep(-0.12, 0.12, 1.5 + churn - up));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {   // (the same cartoon light as toon.gdshader)
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.35, 0.5, ATTENUATION);
	vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
	DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
}
