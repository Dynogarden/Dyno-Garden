// Cartoon water shared by the pond (water.gdshader) and the river, creek and
// pool (flow_water.gdshader): clear turquoise, glowing paler in the shallows
// and deeper blue in the middle, soft white ripple streaks that drift and
// come and go (like brush strokes), a few sparkles, and a white foam line wherever the water
// meets the bank or anything standing in it (found from the scene's depth,
// so it works on any shore by itself).
render_mode cull_disabled, unshaded, depth_draw_never;

uniform vec4 shallow : source_color = vec4(0.48, 0.91, 0.91, 1.0);   // turquoise, near the shore
uniform vec4 deep : source_color = vec4(0.10, 0.72, 0.84, 1.0);      // the middle
uniform vec4 ripple : source_color = vec4(0.90, 0.99, 1.0, 1.0);     // the white streaks
uniform float glow = 0.45;             // how much paler the water glows right along the shore
uniform vec4 foam : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float depth_for_deep = 0.75;   // metres of water until it's fully the deep color
uniform float foam_width = 0.24;       // metres: the foam line where it meets things
uniform float ripple_size = 0.8;       // ripple streaks per metre (about)
uniform float speed = 0.9;             // how fast the ripples drift (downstream in the river)
uniform float clarity = 0.12;          // how much you see through near the shore (0: opaque)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Soft white ripple streaks: short, slightly bent dashes lying across
// the water (rows of cells, one dash in some of them), each slowly
// growing and fading away again. 1 on a streak, 0 elsewhere.
float streaks(vec2 p, float t) {
	vec2 q = p * vec2(1.0, 2.6);
	float row = floor(q.y);
	q.x += hash2(vec2(row, 3.7)).x * 9.0 + t * 0.25 * (hash2(vec2(row, 1.3)).y - 0.5);
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	vec2 h = hash2(cell + vec2(row * 0.0, 11.0));
	float life = sin(t * 0.9 + h.x * 6.2831);          // each one comes and goes
	float on = step(0.35, h.y) * smoothstep(0.0, 0.5, life);
	f.x += (h.y - 0.5) * 0.3;
	f.y += 0.12 * sin(f.x * 5.0 + h.x * 6.0) + (h.x - 0.5) * 0.25;   // a little bent
	float len = (0.26 + 0.18 * h.x) * on;
	float d = length(vec2(f.x / max(len, 0.001), f.y / 0.11));
	return on * (1.0 - smoothstep(0.85, 1.0, d));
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
	// Broad, soft lighter bands drifting through it (light in clear water).
	float bands = smoothstep(0.2, 0.9, sin(p.x * 0.35 + p.y * 0.9 + t * 0.3) * sin(p.x * 0.6 - p.y * 0.4 - t * 0.2) + 0.3);
	c = mix(c, shallow.rgb, bands * 0.22 * k);
	// The shallows glow paler right along the shore.
	float edge = max(1.0 - smoothstep(0.0, foam_width * 3.0, depth), smoothstep(0.55, 0.92, shore));
	c = mix(c, mix(shallow.rgb, vec3(1.0), 0.35), edge * glow);
	// Ripple streaks, big ones and smaller ones.
	float s1 = streaks(p * ripple_size, t);
	float s2 = streaks(p * ripple_size * 1.9 + vec2(5.3, 2.1), t * 1.2 + 2.0);
	c = mix(c, ripple.rgb, max(s1 * 0.9, s2 * 0.55));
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
