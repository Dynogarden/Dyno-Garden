// The sea round the raceway, in the gardens' water style (water_toon.gdshaderinc) but light
// enough for races: how far the shore is and the ripples' shapes come ready-made from two
// little pictures (tools/make_raceway.py) instead of the scene's depth and lots of sums, and nothing is see-through.
shader_type spatial;
render_mode unshaded;

uniform sampler2D shore_map : filter_linear, repeat_disable;    // meters from land: (m + 1) / 11
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable; // red: inside a dash (0.5 = its edge), green: when it comes and goes
uniform vec4 shallow : source_color = vec4(0.47, 0.80, 0.97, 1.0);
uniform vec4 deep : source_color = vec4(0.17, 0.50, 0.88, 1.0);
uniform vec4 ripple : source_color = vec4(0.90, 0.99, 1.0, 1.0);

varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float dashes(vec2 q, float t) {
	vec2 r = texture(ripples, q).rg;
	float e = fwidth(r.r) + 0.03;
	return smoothstep(0.5 - e, 0.5 + e, r.r) * smoothstep(0.0, 0.5, sin(t + r.g * 6.2831));
}

void fragment() {
	float m = texture(shore_map, UV).r * 11.0 - 1.0;
	float t = TIME;
	float wave = sin(p.x * 0.35 + p.y * 0.8 + 2.1 * sin(p.y * 0.11 + p.x * 0.05) + t * 0.3) * sin(p.x * 0.5 - p.y * 0.4 + 1.9 * sin(p.x * 0.13) - t * 0.2);
	float k = smoothstep(0.8, 6.5, m + wave * 0.5);
	vec3 c = mix(shallow.rgb, deep.rgb, k);
	c = mix(c, shallow.rgb, smoothstep(0.2, 0.9, wave + 0.3) * 0.22 * k * (1.0 - smoothstep(6.0, 9.8, m)));                      // soft paler bands drifting
	c = mix(c, mix(shallow.rgb, vec3(1.0), 0.35), (1.0 - smoothstep(0.5, 2.2, m)) * 0.55);      // glowing along the shore
	vec2 far = min(UV, 1.0 - UV);
	float open = smoothstep(0.0, 0.06, min(far.x, far.y));
	vec2 q = p + 0.35 * vec2(sin(p.y * 0.21), sin(p.x * 0.17));
	float s = max(dashes(q * vec2(0.036, 0.094) + vec2(t * 0.004, 0.0), t * 0.8) * 0.9, dashes(q * vec2(0.075, 0.195) + vec2(0.31 - t * 0.006, 0.12), t + 2.0) * 0.5);
	c = mix(c, ripple.rgb, s * open * smoothstep(0.7, 1.3, m));
	// The foam: a scalloped edge rolling in and out, thicker than in the gardens (it's seen from further off).
	float roll = 0.55 + 0.13 * sin(t * 0.9 + p.x * 0.15 + p.y * 0.1) + 0.16 * abs(sin(p.x * 0.8 + p.y * 0.62 + t * 0.25)) + 0.05 * sin(p.x * 2.3 - p.y * 1.9 + t);
	float soft = fwidth(m) + 0.02;
	c = mix(c, mix(shallow.rgb, vec3(1.0), 0.6), (1.0 - smoothstep(roll + 0.2, roll + 0.5, m)) * 0.7);
	c = mix(c, vec3(1.0), (1.0 - smoothstep(roll - soft, roll + soft, m)) * 0.97);
	ALBEDO = c;
}
