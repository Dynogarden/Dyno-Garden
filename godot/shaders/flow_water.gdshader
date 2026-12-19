// The river, the creek and the streams above the waterfalls: water that
// flows along the strip (UV.x runs downstream), with light ripples drifting
// with the current and a pale edge where it meets the bank.
shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec4 deep : source_color = vec4(0.36, 0.68, 0.90, 1.0);
uniform vec4 shine : source_color = vec4(0.88, 0.96, 1.0, 1.0);
uniform float speed = 0.9;      // how fast the ripples drift downstream

void fragment() {
	vec2 uv = UV;
	float along = uv.x * 6.0 - TIME * speed;
	float w = sin(along * 3.0 + sin(uv.y * 9.0 + uv.x * 2.0) * 1.2) * sin(uv.y * 14.0 + along * 0.7);
	float lines = smoothstep(0.72, 0.9, w);
	float edge = smoothstep(0.14, 0.0, min(uv.y, 1.0 - uv.y));
	ALBEDO = mix(deep.rgb, shine.rgb, max(lines * 0.7, edge * 0.75));
}
