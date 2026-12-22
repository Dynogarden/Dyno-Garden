// The raceway's tracks (scripts/raceway.gd): a ribbon with a white edge down
// each side and dashes between the lanes, sharp however close you are. UV.x is
// meters from its middle, UV.y meters along it. water: the waterfall slide,
// with white streaks running down it.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 surface : source_color = vec4(0.91, 0.74, 0.53, 1.0);
uniform vec4 line : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform float half_wide = 3.85;    // to the inside of the edge lines
uniform float lanes = 5.0;
uniform float water = 0.0;
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);

float band(float d, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

void vertex() {
	// A hair nearer the camera than the ground it lies on, more so from far away.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.0004;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float ax = fwidth(UV.x) * 0.75 + 0.0001;
	float ay = fwidth(UV.y) * 0.75 + 0.0001;
	vec3 c = surface.rgb;
	if (water > 0.5) {
		float run = UV.y * 0.45 - TIME * 1.6;
		float row = floor(UV.x * 1.7);
		float h = fract(sin(row * 91.7) * 437.5);
		float f = fract(run * (0.6 + h * 0.5) + h * 7.0);
		float d = fract(UV.x * 1.7) - 0.5;
		c = mix(c, vec3(0.88, 0.98, 1.0), (1.0 - smoothstep(0.10, 0.16, abs(d))) * smoothstep(0.0, 0.06, f) * (1.0 - smoothstep(0.34, 0.4, f)));
	} else {
		float lane = half_wide * 2.0 / lanes;
		float k = (UV.x + half_wide) / lane;
		float near = (k - round(k)) * lane;
		float inside = step(0.5, k) * step(k, lanes - 0.5);
		float dash = band(fract(UV.y / 4.4) * 4.4 - 1.1, 1.1, ay);
		c = mix(c, line.rgb, band(near, 0.06, ax) * dash * inside * 0.9);
	}
	c = mix(c, line.rgb, smoothstep(half_wide - ax, half_wide + ax, abs(UV.x)));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {   // (the same cartoon light as toon.gdshader)
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.35, 0.5, ATTENUATION);
	vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
	DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
}
