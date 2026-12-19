// The pond: pale blue with gently moving light ripples.
shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec4 deep : source_color = vec4(0.42, 0.72, 0.93, 1.0);
uniform vec4 shine : source_color = vec4(0.86, 0.95, 1.0, 1.0);

void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float r = sin(p.x * 3.0 + TIME * 1.2) * sin(p.y * 4.0 - TIME * 0.9);
	float lines = smoothstep(0.82, 0.92, r);
	ALBEDO = mix(deep.rgb, shine.rgb, lines * 0.8);
}
