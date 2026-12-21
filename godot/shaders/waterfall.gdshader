// A waterfall: white water with pale turquoise streaks falling down it,
// foamy at the lip and where it lands. (UV.y is 1 at the top, 0 at the bottom.)
shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec4 water : source_color = vec4(0.70, 0.93, 0.98, 1.0);   // pale turquoise between the white streaks
uniform vec4 foam : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform float speed = 1.4;      // how fast the streaks fall
uniform float streaks = 16.0;   // streaks across

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	// Mostly white falling water with pale turquoise streaks running down
	// it (like the painted falls in the owner's reference), a bit bluer at
	// the sides, and all foam at the lip and where it lands.
	float down = 1.0 - UV.y;
	float col = floor(UV.x * streaks);
	float r = hash(col + 1.0);
	float v = fract(down * 2.0 - TIME * speed * (0.75 + 0.5 * r) + r * 7.0);
	float line = smoothstep(0.25, 0.45, v) * smoothstep(0.95, 0.7, v);
	float inside = fract(UV.x * streaks);
	line *= smoothstep(0.0, 0.25, inside) * smoothstep(1.0, 0.6, inside) * step(0.3, r);
	float side = smoothstep(0.25, 0.0, UV.x) + smoothstep(0.75, 1.0, UV.x);
	vec3 c = mix(foam.rgb, water.rgb, clamp(line * 0.85 + side * 0.6 + 0.12, 0.0, 1.0));
	c = mix(c, foam.rgb, smoothstep(0.86, 1.0, down));
	c = mix(c, foam.rgb, smoothstep(0.2, 0.0, down) * 0.9);
	ALBEDO = c;
}
