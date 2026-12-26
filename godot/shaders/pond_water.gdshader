// The Colosseum's koi pond: the gardens' water (water_toon.gdshaderinc, the
// Orchard's own blues) made light like the raceway's sea: how far the shore, a
// lily pad or a pile is comes ready-made (tools/bake_arena.gd), nothing's see-through.
shader_type spatial;
render_mode unshaded;

uniform sampler2D shore_map : filter_linear, repeat_disable;     // meters: (m + 0.2) / 3.2
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable; // red: inside a dash, green: when it comes and goes
uniform vec4 map_box = vec4(-13.0, -12.0, 26.0, 24.0);           // what the map covers: x, z, size
uniform vec4 shallow : source_color = vec4(0.47, 0.80, 0.97, 1.0);
uniform vec4 deep : source_color = vec4(0.17, 0.50, 0.88, 1.0);
uniform vec4 ripple : source_color = vec4(0.90, 0.99, 1.0, 1.0);
uniform float foam = 0.12;                                       // m of white where it meets something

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
	float m = texture(shore_map, (p - map_box.xy) / map_box.zw).r * 3.2 - 0.2;
	float t = TIME;
	float wave = sin(p.x * 0.35 + p.y * 0.9 + t * 0.3) * sin(p.x * 0.6 - p.y * 0.4 - t * 0.2);
	float k = smoothstep(0.05, 1.7, m + wave * 0.25);
	vec3 c = mix(shallow.rgb, deep.rgb, k);
	c = mix(c, shallow.rgb, smoothstep(0.2, 0.9, wave + 0.3) * 0.24 * k);          // soft paler bands drifting
	c = mix(c, mix(shallow.rgb, vec3(1.0), 0.35), (1.0 - smoothstep(0.1, 0.55, m)) * 0.5);   // glowing along the shore
	float s = max(dashes(p * vec2(0.10, 0.26) + vec2(t * 0.006, 0.0), t * 0.8) * 0.85, dashes(p * vec2(0.19, 0.5) + vec2(0.31 - t * 0.009, 0.12), t + 2.0) * 0.45);
	c = mix(c, ripple.rgb, s * smoothstep(0.15, 0.4, m));
	float lap = foam * (0.8 + 0.25 * sin(p.x * 5.0 + p.y * 4.0 + t * 2.0) + 0.2 * sin(t * 0.9 + p.x));
	float soft = fwidth(m) + 0.01;
	c = mix(c, vec3(1.0), (1.0 - smoothstep(lap - soft, lap + soft, m)) * 0.95);
	ALBEDO = c;
}
