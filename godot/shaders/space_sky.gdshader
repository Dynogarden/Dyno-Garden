// The sky around the floating garden: deep space, a soft violet glow low
// down, cartoon stars and a few big round ones. It must not change over
// time (no TIME): a moving sky makes Godot redo its lighting every frame,
// which halved the frame rate.
shader_type sky;

uniform vec4 top : source_color = vec4(0.07, 0.07, 0.20, 1.0);
uniform vec4 low : source_color = vec4(0.30, 0.22, 0.48, 1.0);      // the glow around the horizon
uniform vec4 below : source_color = vec4(0.05, 0.05, 0.15, 1.0);
uniform vec4 star : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform float star_count = 70.0;   // stars across the sky (cells per side)

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

float stars(vec3 dir, float n, float size) {
	vec3 p = dir * n;
	vec3 cell = floor(p);
	float s = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 c = cell + vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1));
		vec3 h = hash3(c);
		if (h.x > 0.55) continue;
		vec3 at = c + h;
		float d = length(p - at);
		float tw = 0.65 + 0.35 * h.y;   // some brighter, some dimmer
		s = max(s, smoothstep(size, size * 0.4, d) * tw);
	}
	return s;
}

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 c = mix(low.rgb, top.rgb, smoothstep(-0.05, 0.6, y));
	c = mix(c, below.rgb, smoothstep(0.0, -0.5, y));
	// A gentle swirl of nebula color.
	float neb = sin(d.x * 3.1 + d.z * 1.7) * sin(d.y * 2.3 - d.x * 1.3 + 0.7) * 0.5 + 0.5;
	c = mix(c, vec3(0.38, 0.24, 0.52), neb * neb * 0.25);
	c += star.rgb * stars(d, star_count, 0.10);
	c += star.rgb * stars(d.zxy, star_count * 0.35, 0.07) * 1.2;
	COLOR = c;
}
