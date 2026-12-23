// Draft: the lawn's painted greens, shared by the ground and the blades so a
// blade is exactly the color of the patch it grows from: it melts into its
// own patch and only shows where it stands up in front of another green
// (how the owner's grass sketch works).
uniform sampler2D field : filter_linear, repeat_enable;   // r: dark patches, g: light patches, b: deep ones
uniform float field_size = 48.0;                           // m across before it repeats
uniform vec3 dark_mul = vec3(0.80, 0.88, 0.86);
uniform vec3 light_mul = vec3(1.12, 1.06, 0.92);
uniform vec3 deep_mul = vec3(0.66, 0.78, 0.80);
uniform float strokes = 0.0;                               // blade-shaped edges painted on the ground itself

// How much of a patch is here: crisp along its far edge, melting away
// toward the viewer, like a loaded brush lifted off.
float patch_at(vec2 p, int ch, float level) {
	float v = texture(field, p / field_size)[ch];
	float near_v = texture(field, (p + vec2(0.0, 0.5)) / field_size)[ch];
	float w = mix(0.012, 0.13, smoothstep(0.0, 0.03, v - near_v));
	return smoothstep(level, level + w, v);
}

vec3 greens(vec3 base, vec2 p) {
	vec2 q = p;
	if (strokes > 0.0) {
		// Leaning blades: the far edges reach back in points.
		// Two sizes of blade, each its own length and lean, narrow at the tip.
		for (int i = 0; i < 2; i++) {
			float k = i == 0 ? 5.3 : 8.9;
			float x = p.x * k + 0.6 * sin(p.x * 1.3 + p.y * 2.0 + float(i)) + p.y * (i == 0 ? 1.5 : -0.9);
			float r = fract(sin(floor(x) * 12.99 + floor(p.y * 0.7) * 4.1) * 437.5);
			float b = pow(1.0 - abs(fract(x) * 2.0 - 1.0), 1.6);
			q.y += strokes * b * r * (i == 0 ? 1.0 : 0.5);
		}
	}
	vec3 c = base;
	c = mix(c, base * light_mul, patch_at(q, 1, 0.56));
	c = mix(c, base * dark_mul, patch_at(q, 0, 0.55));
	c = mix(c, base * deep_mul, patch_at(q, 2, 0.63));
	return c;
}
