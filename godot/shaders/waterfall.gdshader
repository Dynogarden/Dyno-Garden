// A waterfall: streaks of white falling down a pale blue curtain, foamy at
// the lip and where it lands. (UV.y is 1 at the top, 0 at the bottom.)
shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec4 water : source_color = vec4(0.62, 0.84, 0.98, 1.0);
uniform vec4 foam : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform float speed = 1.4;      // how fast the streaks fall
uniform float streaks = 16.0;   // streaks across

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	float down = 1.0 - UV.y;
	float col = floor(UV.x * streaks);
	float r = hash(col + 1.0);
	float v = fract(down * 2.5 - TIME * speed * (0.75 + 0.5 * r) + r * 7.0);
	float streak = smoothstep(0.45, 0.7, v) * smoothstep(1.0, 0.8, v);
	float soft = sin(UV.x * 37.0 + r * 3.0) * 0.5 + 0.5;
	vec3 c = mix(water.rgb, foam.rgb, streak * 0.8 + soft * 0.12);
	c = mix(c, foam.rgb, smoothstep(0.8, 1.0, down));
	c = mix(c, foam.rgb, smoothstep(0.1, 0.0, down) * 0.7);
	ALBEDO = c;
}
