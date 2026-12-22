// Glowing arrows running along the track the way a race goes next
// (scripts/raceway.gd). UV.x is meters from the middle, UV.y meters along,
// COLOR.a fades the ends.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	float v = UV.y + abs(UV.x) * 0.85 - TIME * 4.2;
	float f = abs(fract(v / 2.8) - 0.5) * 2.8;            // meters from the middle of a stripe
	float aa = fwidth(v) * 0.8 + 0.001;
	float fill = 1.0 - smoothstep(0.5 - aa, 0.5 + aa, f);
	float rim = 1.0 - smoothstep(0.72 - aa, 0.72 + aa, f);
	float in_it = 1.0 - smoothstep(1.62, 1.66, abs(UV.x));
	ALBEDO = mix(vec3(1.0), tint.rgb, fill);
	ALPHA = rim * in_it * COLOR.a;
}
