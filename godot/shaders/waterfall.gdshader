// A waterfall: blue water with white streaks falling down it, foamy at the
// lip, and at the bottom it breaks into froth and fades away into the pool
// it lands in (no hard edge). (UV.y is 1 at the top, 0 at the bottom.)
shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_opaque;

uniform vec4 water : source_color = vec4(0.36, 0.78, 0.93, 1.0);   // the falling water's own color
uniform vec4 foam : source_color = vec4(0.97, 0.99, 1.0, 1.0);     // the white streaks, lip and froth
uniform float speed = 1.4;      // how fast the streaks fall
uniform float streaks = 16.0;   // streaks across
uniform float fade = 0.22;      // how much of the bottom fades into the pool

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float down = 1.0 - UV.y;
	// White streaks running down the blue (like the painted falls in the
	// owner's reference, colors the other way round).
	float col = floor(UV.x * streaks);
	float r = hash(col + 1.0);
	float v = fract(down * 2.0 - TIME * speed * (0.75 + 0.5 * r) + r * 7.0);
	float line = smoothstep(0.25, 0.45, v) * smoothstep(0.95, 0.7, v);
	float inside = fract(UV.x * streaks);
	line *= smoothstep(0.0, 0.25, inside) * smoothstep(1.0, 0.6, inside) * step(0.3, r);
	float side = smoothstep(0.25, 0.0, UV.x) + smoothstep(0.75, 1.0, UV.x);
	vec3 c = mix(water.rgb, water.rgb * 0.82, clamp(side, 0.0, 1.0) * 0.6);   // a little deeper at the sides
	c = mix(c, foam.rgb, line * 0.85);
	c = mix(c, foam.rgb, smoothstep(0.1, 0.0, down) * 0.8);   // the lip
	// The bottom: churning froth that thins out and fades into the pool.
	float n = noise(vec2(UV.x * 9.0, down * 7.0 - TIME * speed * 1.3));
	float n2 = noise(vec2(UV.x * 17.0 + 3.0, down * 13.0 - TIME * speed * 2.1));
	float low = smoothstep(1.0 - fade * 1.6, 1.0 - fade * 0.4, down);
	c = mix(c, foam.rgb, low * smoothstep(0.35, 0.75, n * 0.7 + n2 * 0.5) * 0.9);
	ALBEDO = c;
	float edge = (1.0 - down) / fade + (n * 0.6 + n2 * 0.4 - 0.5) * 0.9;   // a ragged edge, not a straight line
	ALPHA = clamp(edge, 0.0, 1.0);
}
