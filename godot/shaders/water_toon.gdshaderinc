// Cartoon water shared by the pond (water.gdshader) and the river, creek and
// pool (flow_water.gdshader): flat colors, deeper toward the middle, drifting
// ripple cells, a few sparkles, and a white foam line wherever the water
// meets the bank or anything standing in it (found from the scene's depth,
// so it works on any shore by itself).
render_mode cull_disabled, unshaded, depth_draw_never;

uniform vec4 shallow : source_color = vec4(0.56, 0.82, 0.96, 1.0);
uniform vec4 deep : source_color = vec4(0.30, 0.60, 0.88, 1.0);
uniform vec4 ripple : source_color = vec4(0.80, 0.93, 1.0, 1.0);
uniform vec4 foam : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float depth_for_deep = 0.55;   // metres of water until it's fully the deep color
uniform float foam_width = 0.24;       // metres: the foam line where it meets things
uniform float ripple_size = 0.8;       // ripple cells per metre
uniform float speed = 0.9;             // how fast the ripples drift (downstream in the river)
uniform float clarity = 0.12;          // how much you see through near the shore (0: opaque)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Distance to the nearest cell edge (small on the lines between cells).
float cells(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g);
			o = 0.5 + 0.4 * sin(t + 6.2831 * o);
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return d2 - d1;
}

// How deep the water is here: from the surface to whatever's behind it.
float water_depth(vec2 screen_uv, vec3 vertex, mat4 inv_proj) {
	float raw = texture(depth_tex, screen_uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The web's renderer (Compatibility) stores depth 0 to 1 but works in -1 to 1.
	raw = raw * 2.0 - 1.0;
#endif
	vec4 behind = inv_proj * vec4(screen_uv * 2.0 - 1.0, raw, 1.0);
	behind.xyz /= behind.w;
	return max(0.0, length(behind.xyz) - length(vertex));
}

// shore: 0 in open water, 1 right at the water's own outline (the pond's
// oval, the river's banks), so the shore gets foam and paler water even
// where the bank is too steep for the depth to show it.
vec3 water_color(vec2 p, float depth, float t, float shore, out float alpha) {
	float k = smoothstep(0.0, depth_for_deep, depth) * (1.0 - smoothstep(0.35, 0.9, shore));
	vec3 c = mix(shallow.rgb, deep.rgb, k);
	// Ripple lines: the edges of slowly drifting cells, two layers.
	float a = cells(p * ripple_size, t * 0.8);
	float b = cells(p * ripple_size * 1.7 + vec2(3.1, 1.7), t * 1.1 + 1.3);
	float lines = max(step(a, 0.035), step(b, 0.03) * 0.5);
	// ...only in drifting patches, so it reads as ripples, not tiles.
	float patches = smoothstep(0.1, 0.55, sin(p.x * 0.8 + t * 0.6) * sin(p.y * 0.9 - t * 0.45) + 0.25);
	c = mix(c, ripple.rgb, lines * patches * mix(0.85, 0.6, k));
	// Sparkles that blink on and off.
	vec2 cell = floor(p * 2.3);
	float h = hash2(cell).x;
	float blink = step(0.965, h) * step(0.6, sin(t * 2.5 + h * 50.0));
	vec2 fp = fract(p * 2.3) - 0.5;
	c = mix(c, vec3(1.0), blink * step(length(fp), 0.09));
	// Foam where it meets the shore (wobbling a little).
	float wob = foam_width * (0.75 + 0.25 * sin(p.x * 5.0 + p.y * 4.0 + t * 2.0));
	float f = max(1.0 - smoothstep(wob * 0.7, wob, depth), smoothstep(0.9, 0.95, shore + 0.03 * sin(p.x * 3.0 + p.y * 2.0 + t * 1.5)));
	c = mix(c, foam.rgb, f * 0.95);
	alpha = mix(1.0 - clarity, 1.0, max(k, f));
	return c;
}
