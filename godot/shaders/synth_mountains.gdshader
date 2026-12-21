// Neon Night's distant mountains: soft purple silhouettes, a little paler
// toward their feet (haze), with a faint glowing rim along the ridge.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec4 body : source_color = vec4(0.22, 0.13, 0.42, 1.0);
uniform vec4 haze : source_color = vec4(0.42, 0.24, 0.62, 1.0);
uniform vec4 rim : source_color = vec4(0.95, 0.55, 0.95, 1.0);
uniform float rim_amount = 0.35;

void fragment() {
	// UV.y: 1 on the ridge, 0 at the foot.
	vec3 c = mix(haze.rgb, body.rgb, smoothstep(0.0, 0.8, UV.y));
	float edge = smoothstep(0.95, 1.0, UV.y) * rim_amount;
	ALBEDO = mix(c, rim.rgb, edge);
}
