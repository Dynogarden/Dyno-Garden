// The raceway's roads (scripts/raceway.gd), all of them one shape
// (make_raceway.py "The roads"): dashes between the lanes, sharp however close
// you are. UV.x is meters from a road's middle, UV.y meters along it. COLOR: how much
// of its color is the Power roads' (red) and the beach's (green), so they melt into each
// other, and how much it's open road (alpha): dashes and strokes fade out where roads
// meet. (The kerbs: raceway_kerb.gdshader; the waterfall slide: raceway_falls.gdshader.)
shader_type spatial;
render_mode cull_disabled;

uniform vec4 run : source_color = vec4(0.91, 0.74, 0.53, 1.0);
uniform vec4 power : source_color = vec4(0.91, 0.6, 0.4, 1.0);
uniform vec4 shore : source_color = vec4(0.95, 0.81, 0.57, 1.0);
uniform vec4 line : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform float half_wide = 3.85;    // to the inside of the edge lines
uniform float lanes = 5.0;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;   // the sea's ripples.png, here as brush strokes along the track
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);

float band(float d, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

varying vec4 mixed;

void vertex() {
	mixed = COLOR;
	// A hair nearer the camera than the ground it lies on, more so from far away.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.0004;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float ax = fwidth(UV.x) * 0.75 + 0.0001;
	float ay = fwidth(UV.y) * 0.75 + 0.0001;
	float open = mixed.a;
	vec3 surface = mix(mix(run.rgb, power.rgb, smoothstep(0.0, 1.0, mixed.r)), shore.rgb, smoothstep(0.0, 1.0, mixed.g));
	float lane = half_wide * 2.0 / lanes;
	float k = (UV.x + half_wide) / lane;
	// Painted like the lawns: big soft-edged patches, every other lane a touch
	// paler, and long brush strokes the way the dinos run.
	vec3 c = surface * (1.0 + open * (0.03 * mod(floor(k), 2.0) - 0.015));
	float patchy = sin(UV.x * 0.8 + 2.0 * sin(UV.y * 0.19)) * sin(UV.y * 0.31 + UV.x * 0.45);
	c *= 1.0 - 0.055 * open * smoothstep(0.10, 0.22, patchy);
	float near_by = open * (1.0 - smoothstep(0.05, 0.22, fwidth(UV.y)));
	float stroke = smoothstep(0.42, 0.62, texture(brush, vec2(UV.y * 0.021, UV.x * 0.085)).r);
	float fine = smoothstep(0.42, 0.62, texture(brush, vec2(UV.y * 0.045 + 0.37, UV.x * 0.16)).r);
	c = mix(c, mix(surface, vec3(1.0, 0.97, 0.88), 0.34), stroke * 0.38 * near_by);
	c *= 1.0 - 0.05 * fine * near_by;
	float near = (k - round(k)) * lane;
	float inside = step(0.5, k) * step(k, lanes - 0.5);
	float dash = band(fract(UV.y / 4.4) * 4.4 - 1.1, 1.1, ay);
	c = mix(c, line.rgb, band(near, 0.06, ax) * dash * inside * open * 0.9);
	c *= 1.0 - 0.13 * open * smoothstep(half_wide - 0.34, half_wide, abs(UV.x));   // (a little shade against the kerb)
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {   // (the same cartoon light as toon.gdshader)
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.35, 0.5, ATTENUATION);
	vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
	DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
}
